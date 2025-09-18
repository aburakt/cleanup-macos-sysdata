#!/usr/bin/env bash
# General macOS "System Data" cleanup (cache/log/tmp; optional modules for system folders, browsers, Xcode, simulators, Docker, iOS backups, Time Machine, Homebrew)
# Usage examples:
#   bash scripts/cleanup-macos-sysdata.sh --dry-run
#   bash scripts/cleanup-macos-sysdata.sh --yes --browsers --include-xcode --include-simulators
#   sudo bash scripts/cleanup-macos-sysdata.sh --system-caches --system-logs --tm-local-snapshots --yes

set -euo pipefail

if [[ -t 1 ]]; then
  BOLD=$'\033[1m'; DIM=$'\033[2m'; RED=$'\033[31m'; YEL=$'\033[33m'; GRN=$'\033[32m'; BLU=$'\033[34m'; RST=$'\033[0m'
else
  BOLD=""; DIM=""; RED=""; YEL=""; GRN=""; BLU=""; RST=""
fi
rule(){ printf "${DIM}────────────────────────────────────────────────────────────────────${RST}\n"; }
title(){ printf "\n${BOLD}%s${RST}\n" "$1"; rule; }
info(){ printf "  ${BLU}➤${RST} %s\n" "$1"; }
ok(){ printf "  ${GRN}✓${RST} %s\n" "$1"; }
warn(){ printf "  ${YEL}!${RST} %s\n" "$1"; }
err(){ printf "  ${RED}✗${RST} %s\n" "$1" >&2; }
step(){ printf "\n${BOLD}[%s]${RST} %s\n" "$1" "$2"; }

DRY_RUN=false
ASSUME_YES=false
DAYS=0
DO_USER_CACHES=true
DO_USER_LOGS=true
DO_USER_TMP=true
DO_SYSTEM_CACHES=false
DO_SYSTEM_LOGS=false
DO_TM_SNAPSHOTS=false
DO_BREW=false
DO_BROWSERS=false
DO_XCODE=false
DO_SIMULATORS=false
DO_DOCKER=false
DO_IOS_BACKUPS=false

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=true ;;
    --yes|-y)  ASSUME_YES=true ;;
    --days) shift; DAYS="${1:-0}";;
    --user-caches) DO_USER_CACHES=true ;;
    --no-user-caches) DO_USER_CACHES=false ;;
    --logs) DO_USER_LOGS=true ;;
    --no-logs) DO_USER_LOGS=false ;;
    --tmp) DO_USER_TMP=true ;;
    --no-tmp) DO_USER_TMP=false ;;
    --system-caches) DO_SYSTEM_CACHES=true ;;
    --system-logs) DO_SYSTEM_LOGS=true ;;
    --tm-local-snapshots) DO_TM_SNAPSHOTS=true ;;
    --include-homebrew|--include-brew|--include-homebrew-cleanup) DO_BREW=true ;;
    --browsers) DO_BROWSERS=true ;;
    --include-xcode) DO_XCODE=true ;;
    --include-simulators) DO_SIMULATORS=true ;;
    --include-docker) DO_DOCKER=true ;;
    --include-ios-backups) DO_IOS_BACKUPS=true ;;
    *) ;;
  esac
done

[[ "${OSTYPE:-}" == darwin* ]] || { err "Supported on macOS only."; exit 1; }

exists(){ command -v "$1" >/dev/null 2>&1; }
age_pred(){ [[ "$DAYS" -gt 0 ]] && printf -- "-mtime +%d" "$DAYS" || printf ""; }
rm_contents(){
  local dir="$1" pred="$2"
  [[ -d "$dir" ]] || return 0
  if $DRY_RUN; then
    info "[dry] Would clean: $dir (min age: ${DAYS} days)"
    find "$dir" -mindepth 1 ${pred:+$pred} -print 2>/dev/null || true
  else
    find "$dir" -mindepth 1 ${pred:+$pred} -exec rm -rf {} + 2>/dev/null || true
  fi
}
rm_paths(){ shift || true; for p in "$@"; do [[ -e "$p" || -L "$p" ]] || continue; $DRY_RUN && info "[dry] rm -rf \"$p\"" || rm -rf "$p"; done; }
du_kb(){ local t=0 s; for p in "$@"; do [[ -e "$p" || -L "$p" ]] || continue; s=$(du -sk "$p" 2>/dev/null|awk '{print $1}'); t=$((t+${s:-0})); done; echo "$t"; }
kb_h(){ awk -v kb="$1" 'BEGIN{ if(kb<1024){printf "%.0f KB",kb;exit} mb=kb/1024; if(mb<1024){printf "%.1f MB",mb;exit} gb=mb/1024; printf "%.2f GB",gb }'; }
confirm(){ $ASSUME_YES && return 0; printf "\n${DIM}Selected items will be deleted. Disable dry-run to actually remove data.${RST}\nContinue? [y/N] "; read -r a; [[ "$a" =~ ^[Yy]$ ]]; }

USER_CACHE_DIRS=("$HOME/Library/Caches" "$HOME/Library/Containers/*/Data/Library/Caches" "$HOME/Library/Group Containers/*/Library/Caches")
USER_LOG_DIRS=("$HOME/Library/Logs" "$HOME/Library/Containers/*/Data/Library/Logs" "$HOME/Library/Group Containers/*/Library/Logs" "$HOME/Library/Logs/DiagnosticReports" "$HOME/Library/Application Support/CrashReporter")
USER_TMP_DIRS=("$HOME/Library/Application Support/Code/Cache" "$HOME/Library/Application Support/Code/CachedData" "$HOME/Library/Application Support/Slack/Cache" "$HOME/Library/Application Support/Slack/Service Worker/CacheStorage" "${TMPDIR%/}")
SYSTEM_CACHE_DIRS=("/Library/Caches" "/System/Library/Caches")
SYSTEM_LOG_DIRS=("/Library/Logs" "/Library/Logs/DiagnosticReports" "/private/var/log")
BROWSER_CACHE_PATHS=("$HOME/Library/Caches/com.apple.Safari" "$HOME/Library/Safari/Favicon Cache" "$HOME/Library/Caches/Google/Chrome" "$HOME/Library/Application Support/Google/Chrome/Default/Service Worker/CacheStorage" "$HOME/Library/Caches/Microsoft Edge" "$HOME/Library/Application Support/Microsoft Edge/Default/Service Worker/CacheStorage")
XCODE_PATHS=("$HOME/Library/Developer/Xcode/DerivedData" "$HOME/Library/Developer/Xcode/Archives")
SIMULATOR_PATHS=("$HOME/Library/Developer/CoreSimulator/Devices" "$HOME/Library/Logs/CoreSimulator")
DOCKER_PATHS=("$HOME/Library/Containers/com.docker.docker/Data/vms/0" "$HOME/Library/Containers/com.docker.docker/Data/docker")
IOS_BACKUPS_PATHS=("$HOME/Library/Application Support/MobileSync/Backup" "$HOME/Library/iTunes/iPhone Software Updates" "$HOME/Library/Application Support/iTunes/iPhone Software Updates")

printf "\n${BOLD}🧹 macOS System Data Cleanup${RST}\n"; rule
info "Dry-run: $($DRY_RUN && echo 'Enabled' || echo 'Disabled')"; info "Age filter: ${DAYS}"
info "Blocks: user_caches=${DO_USER_CACHES}, user_logs=${DO_USER_LOGS}, user_tmp=${DO_USER_TMP}, system_caches=${DO_SYSTEM_CACHES}, system_logs=${DO_SYSTEM_LOGS}"
info "Extras: tm_snapshots=${DO_TM_SNAPSHOTS}, homebrew=${DO_BREW}, browsers=${DO_BROWSERS}, xcode=${DO_XCODE}, simulators=${DO_SIMULATORS}, docker=${DO_DOCKER}, ios_backups=${DO_IOS_BACKUPS}"

step "Prep" "Estimating size"
EST=()
$DO_USER_CACHES && EST+=("${USER_CACHE_DIRS[@]}")
$DO_USER_LOGS && EST+=("${USER_LOG_DIRS[@]}")
$DO_USER_TMP && EST+=("${USER_TMP_DIRS[@]}")
$DO_SYSTEM_CACHES && EST+=("${SYSTEM_CACHE_DIRS[@]}")
$DO_SYSTEM_LOGS && EST+=("${SYSTEM_LOG_DIRS[@]}")
$DO_BROWSERS && EST+=("${BROWSER_CACHE_PATHS[@]}")
$DO_XCODE && EST+=("${XCODE_PATHS[@]}")
$DO_SIMULATORS && EST+=("${SIMULATOR_PATHS[@]}")
$DO_DOCKER && EST+=("${DOCKER_PATHS[@]}")
$DO_IOS_BACKUPS && EST+=("${IOS_BACKUPS_PATHS[@]}")
BEFORE_KB=$(du_kb "${EST[@]}")
info "Estimated reclaimable space: ${BOLD}$(kb_h "$BEFORE_KB")${RST}"
confirm || { warn "Cancelled."; exit 0; }

if $DO_USER_CACHES; then step "1" "User caches"; P="$(age_pred)"; for d in "${USER_CACHE_DIRS[@]}"; do rm_contents "$d" "$P"; done; ok "User caches cleared"; fi
if $DO_USER_LOGS; then step "2" "User logs"; P="$(age_pred)"; for d in "${USER_LOG_DIRS[@]}"; do rm_contents "$d" "$P"; done; ok "User logs cleared"; fi
if $DO_USER_TMP; then step "3" "User temp"; P="$(age_pred)"; for d in "${USER_TMP_DIRS[@]}"; do rm_contents "$d" "$P"; done; ok "User temp cleared"; fi
if $DO_SYSTEM_CACHES; then step "4" "System caches"; [[ $EUID -ne 0 ]] && warn "Consider sudo for system paths"; P="$(age_pred)"; for d in "${SYSTEM_CACHE_DIRS[@]}"; do rm_contents "$d" "$P"; done; ok "System caches cleared"; fi
if $DO_SYSTEM_LOGS; then step "5" "System logs"; [[ $EUID -ne 0 ]] && warn "Consider sudo for system paths"; P="$(age_pred)"; for d in "${SYSTEM_LOG_DIRS[@]}"; do rm_contents "$d" "$P"; done; ok "System logs cleared"; fi
if $DO_BROWSERS; then step "6" "Browser caches"; rm_paths "" "${BROWSER_CACHE_PATHS[@]}"; ok "Browser caches cleared"; fi
if $DO_XCODE; then step "7" "Xcode"; rm_paths "" "${XCODE_PATHS[@]}"; ok "Xcode data cleared"; fi
if $DO_SIMULATORS; then step "8" "Simulators"; exists xcrun && { $DRY_RUN || xcrun simctl shutdown all || true; $DRY_RUN || xcrun simctl delete unavailable || true; }; rm_paths "" "${SIMULATOR_PATHS[@]}"; ok "Simulators cleared"; fi
if $DO_DOCKER; then step "9" "Docker"; warn "Docker images/containers/volumes will need to be recreated"; rm_paths "" "${DOCKER_PATHS[@]}"; ok "Docker data cleared"; fi
if $DO_IOS_BACKUPS; then step "10" "iOS backups"; rm_paths "" "${IOS_BACKUPS_PATHS[@]}"; ok "iOS backups cleared"; fi
if $DO_TM_SNAPSHOTS; then step "11" "Time Machine snapshots"; if exists tmutil; then
  if $DRY_RUN; then
    info "[dry] tmutil listlocalsnapshots /"
    tmutil listlocalsnapshots / || true
    info "[dry] tmutil thinlocalsnapshots / 999999999 4"
  else
    tmutil thinlocalsnapshots / 999999999 4 || true
  fi
  ok "Time Machine snapshots handled"
else
  warn "tmutil not found"
fi; fi
if $DO_BREW; then step "12" "Homebrew"; if exists brew; then $DRY_RUN && { info "[dry] brew cleanup -n"; brew cleanup -n || true; } || brew cleanup -s || true; ok "Homebrew cache cleared"; else info "brew not found"; fi; fi

AFTER_KB=$(du_kb "${EST[@]}"); FREED=$(( BEFORE_KB - AFTER_KB )); [[ $FREED -lt 0 ]] && FREED=0

title "Summary"
printf "  Before:      ${BOLD}%s${RST}\n" "$(kb_h "$BEFORE_KB")"
printf "  After:       ${BOLD}%s${RST}\n" "$(kb_h "$AFTER_KB")"
printf "  Reclaimed:   ${GRN}%s${RST}\n" "$(kb_h "$FREED")"
printf "\n${DIM}Notes:${RST}\n"
printf "  • --days N applies only to cache/log pruning.\n"
printf "  • Use sudo for system folders when needed.\n"
printf "  • Xcode/Simulator/Docker/iOS backup modules free significant space but require re-downloads afterwards.\n"
$DRY_RUN && warn "Dry-run was enabled; nothing was deleted."
printf "\n"
