#!/usr/bin/env bash
# Safely reduces macOS "System Data" usage produced during React Native development.
# Usage:
#   chmod +x scripts/cleanup-rn-macos.sh
#   scripts/cleanup-rn-macos.sh
#   scripts/cleanup-rn-macos.sh --yes --project ~/Projects/my-rn-app
#   scripts/cleanup-rn-macos.sh --dry-run --wipe-simulators

set -euo pipefail

if [[ -t 1 ]]; then
  BOLD=$'\033[1m'; DIM=$'\033[2m'; RED=$'\033[31m'; YEL=$'\033[33m'; GRN=$'\033[32m'; BLU=$'\033[34m'; RST=$'\033[0m'
else
  BOLD=""; DIM=""; RED=""; YEL=""; GRN=""; BLU=""; RST=""
fi
rule() { printf "${DIM}────────────────────────────────────────────────────────────────────${RST}\n"; }
title(){ printf "\n${BOLD}%s${RST}\n" "$1"; rule; }
info(){ printf "  ${BLU}➤${RST} %s\n" "$1"; }
ok()  { printf "  ${GRN}✓${RST} %s\n" "$1"; }
warn(){ printf "  ${YEL}!${RST} %s\n" "$1"; }
err() { printf "  ${RED}✗${RST} %s\n" "$1" >&2; }
step(){ printf "\n${BOLD}[%s]${RST} %s\n" "$1" "$2"; }

DRY_RUN=false
ASSUME_YES=false
PROJECT_DIR=""
WIPE_SIMULATORS=false
PRUNE_SIMULATORS=true

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=true ;;
    --yes|-y)  ASSUME_YES=true ;;
    --project) shift; PROJECT_DIR="${1:-}";;
    --project=*) PROJECT_DIR="${arg#*=}" ;;
    --wipe-simulators) WIPE_SIMULATORS=true; PRUNE_SIMULATORS=false ;;
    --prune-simulators) PRUNE_SIMULATORS=true; WIPE_SIMULATORS=false ;;
    *) ;;
  esac
done

if [[ "${OSTYPE:-}" != darwin* ]]; then err "Supported on macOS only."; exit 1; fi

exists(){ command -v "$1" >/dev/null 2>&1; }
calc_total_kb(){
  local total=0 s
  for p in "$@"; do
    [[ -e "$p" || -L "$p" ]] || continue
    s=$(du -sk "$p" 2>/dev/null | awk '{print $1}')
    total=$(( total + ${s:-0} ))
  done
  echo "$total"
}
kb_h(){
  awk -v kb="$1" 'BEGIN{ if(kb<1024){printf "%.0f KB",kb;exit} mb=kb/1024; if(mb<1024){printf "%.1f MB",mb;exit} gb=mb/1024; printf "%.2f GB",gb }'
}
run(){ $DRY_RUN && info "[dry] $*" || eval "$*"; }
rmrf(){
  local p="$1"
  if [[ -e "$p" || -L "$p" ]]; then
    $DRY_RUN && info "[dry] rm -rf \"$p\"" || rm -rf "$p"
  fi
}

XCODE_DERIVED="$HOME/Library/Developer/Xcode/DerivedData"
SIM_DEVICES="$HOME/Library/Developer/CoreSimulator/Devices"
SIM_LOGS="$HOME/Library/Logs/CoreSimulator"
METRO_TMP_1="${TMPDIR%/}/metro-*"
METRO_TMP_2="${TMPDIR%/}/react-*"
GRADLE_USER="$HOME/.gradle/caches"
ANDROID_AVD="$HOME/.android/avd"
COCOAPODS_CACHE="$HOME/Library/Caches/CocoaPods"
COCOAPODS_REPOS="$HOME/.cocoapods"
NPM_CACHE="$(npm config get cache 2>/dev/null || echo "$HOME/.npm")"
YARN_CACHE="$HOME/Library/Caches/Yarn"
PNPM_STORE="$(pnpm store path 2>/dev/null || true)"
PROJ_IOS_BUILD=""; PROJ_ANDROID_BUILD=""; PROJ_GRADLE_LOCAL=""; PROJ_PODS=""

if [[ -n "$PROJECT_DIR" && -d "$PROJECT_DIR" ]]; then
  PROJ_IOS_BUILD="$PROJECT_DIR/ios/build"
  PROJ_ANDROID_BUILD="$PROJECT_DIR/android/app/build"
  PROJ_GRADLE_LOCAL="$PROJECT_DIR/android/.gradle"
  PROJ_PODS="$PROJECT_DIR/ios/Pods"
fi

TARGETS=(
  "$XCODE_DERIVED" "$SIM_LOGS" "$METRO_TMP_1" "$METRO_TMP_2" "$GRADLE_USER"
  "$ANDROID_AVD" "$COCOAPODS_CACHE" "$COCOAPODS_REPOS" "$NPM_CACHE"
  "$YARN_CACHE" "$PNPM_STORE" "$PROJ_IOS_BUILD" "$PROJ_ANDROID_BUILD"
  "$PROJ_GRADLE_LOCAL" "$PROJ_PODS"
)

printf "\n${BOLD}🧹 React Native macOS Cleanup${RST}\n"; rule
step "Prep" "Gathering initial size…"
BEFORE_KB=$(calc_total_kb "${TARGETS[@]}")
info "Estimated reclaimable space: ${BOLD}$(kb_h "$BEFORE_KB")${RST}"

$ASSUME_YES || {
  printf "\n${DIM}DerivedData, simulator caches, Metro, Gradle/CocoaPods caches, and project builds will be removed.${RST}\nProceed? [y/N] ";
  read -r a; [[ "$a" =~ ^[Yy]$ ]] || { warn "Cancelled."; exit 0; };
}

step "1" "Stop related services"
exists watchman && run watchman watch-del-all || warn "watchman not found"
exists xcrun && run "xcrun simctl shutdown all || true" || warn "xcrun not found"

step "2" "iOS Simulators"
if $WIPE_SIMULATORS; then
  warn "All simulator disk images will be deleted"
  rmrf "$SIM_DEVICES"
else
  exists xcrun && run "xcrun simctl delete unavailable || true"
  rmrf "$SIM_LOGS"
fi
ok "Simulators cleared"

step "3" "Xcode DerivedData"
rmrf "$XCODE_DERIVED"; ok "DerivedData cleared"

step "4" "Metro temp files"
rmrf "$METRO_TMP_1"; rmrf "$METRO_TMP_2"; ok "Metro temp cleared"

step "5" "Android & Gradle"
rmrf "$GRADLE_USER"; rmrf "$ANDROID_AVD"; rmrf "$PROJ_GRADLE_LOCAL"; rmrf "$PROJ_ANDROID_BUILD"; ok "Android/Gradle cleared"

step "6" "CocoaPods"
rmrf "$COCOAPODS_CACHE"; rmrf "$COCOAPODS_REPOS"; rmrf "$PROJ_PODS"; ok "CocoaPods cleared"

step "7" "Node package caches"
exists npm  && run "npm cache clean --force" || info "npm not found"
exists yarn && run "yarn cache clean || true" || info "yarn not found"
if exists pnpm; then run "pnpm store prune || true"; [[ -n "$PNPM_STORE" ]] && rmrf "$PNPM_STORE"; fi
ok "Node caches cleared"

step "8" "Homebrew (optional)"
exists brew && run "brew cleanup -s" || info "brew not found"

AFTER_KB=$(calc_total_kb "${TARGETS[@]}")
FREED=$(( BEFORE_KB - AFTER_KB )); [[ $FREED -lt 0 ]] && FREED=0

title "Summary"
printf "  Before:      ${BOLD}%s${RST}\n" "$(kb_h "$BEFORE_KB")"
printf "  After:       ${BOLD}%s${RST}\n" "$(kb_h "$AFTER_KB")"
printf "  Reclaimed:   ${GRN}%s${RST}\n" "$(kb_h "$FREED")"
printf "\n${DIM}Notes:${RST}\n"
printf "  • If Pods were removed, reinstall with: cd ios && pod install\n"
printf "  • Android SDK/Gradle caches wipe will extend the next build.\n"
$DRY_RUN && warn "Dry-run was enabled; nothing was deleted."
printf "\n"
