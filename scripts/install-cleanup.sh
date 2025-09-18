#!/usr/bin/env bash
# Installs wrapper commands for macOS System Data cleanup scripts without requiring manual chmod.

set -euo pipefail

DEFAULT_BIN="$HOME/.local/bin"
DEFAULT_RC="$HOME/.zshrc"
TARGET_DIR="$DEFAULT_BIN"
SHELL_RC="$DEFAULT_RC"
UPDATE_RC=true

usage() {
  cat <<USAGE
Usage: bash scripts/install-cleanup.sh [options]

Options:
  --bin-dir PATH     Directory for the command wrappers (default: $DEFAULT_BIN)
  --shell-rc FILE    Shell rc file to update with PATH export (default: $DEFAULT_RC)
  --no-shell-rc      Skip editing a shell rc file; print manual instructions instead
  --only-sysdata     Install only the general macOS System Data cleanup command
  --only-rn          Install only the React Native cleanup command
  --both             Install both commands (default)
  -h, --help         Show this help message
USAGE
}

expand_path() {
  local input="$1"
  if [[ "$input" == "~" ]]; then
    printf '%s' "$HOME"
  elif [[ "$input" == ~/* ]]; then
    printf '%s/%s' "$HOME" "${input#~/}"
  else
    printf '%s' "$input"
  fi
}

INSTALL_SCOPE="both"
SCOPE_SET=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --bin-dir)
      [[ $# -ge 2 ]] || { printf 'Error: --bin-dir requires a value\n' >&2; usage; exit 1; }
      TARGET_DIR="$2"
      shift 2
      ;;
    --bin-dir=*)
      TARGET_DIR="${1#*=}"
      shift
      ;;
    --shell-rc)
      [[ $# -ge 2 ]] || { printf 'Error: --shell-rc requires a value\n' >&2; usage; exit 1; }
      SHELL_RC="$2"
      shift 2
      ;;
    --shell-rc=*)
      SHELL_RC="${1#*=}"
      shift
      ;;
    --no-shell-rc)
      UPDATE_RC=false
      shift
      ;;
    --only-sysdata)
      INSTALL_SCOPE="sysdata"
      SCOPE_SET=true
      shift
      ;;
    --only-rn)
      INSTALL_SCOPE="rn"
      SCOPE_SET=true
      shift
      ;;
    --both)
      INSTALL_SCOPE="both"
      SCOPE_SET=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'Error: unknown option %s\n\n' "$1" >&2
      usage
      exit 1
      ;;
  esac
done

TARGET_DIR="$(expand_path "$TARGET_DIR")"
SHELL_RC="$(expand_path "$SHELL_RC")"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

mkdir -p "$TARGET_DIR"

printf 'Installing cleanup commands into %s\n' "$TARGET_DIR"

declare -A WRAPPERS=(
  [cleanup-macos-sysdata]="scripts/cleanup-macos-sysdata.sh"
  [cleanup-rn-macos]="scripts/cleanup-rn-macos.sh"
)

# Decide which wrappers to install
TO_INSTALL=()
if $SCOPE_SET; then
  case "$INSTALL_SCOPE" in
    sysdata) TO_INSTALL+=("cleanup-macos-sysdata") ;;
    rn)      TO_INSTALL+=("cleanup-rn-macos") ;;
    both)    TO_INSTALL+=("cleanup-macos-sysdata" "cleanup-rn-macos") ;;
  esac
else
  # Interactive prompt if run in a TTY and no explicit scope flags were provided
  if [[ -t 0 ]]; then
    printf '\nWhich commands to install? / Hangi komutlar kurulsun?\n'
    printf '  [1] cleanup-macos-sysdata (general)\n'
    printf '  [2] cleanup-rn-macos (React Native)\n'
    printf '  [3] Both / İkisi birden (default)\n'
    printf '> '
    read -r choice || true
    case "${choice:-3}" in
      1) TO_INSTALL+=("cleanup-macos-sysdata") ;;
      2) TO_INSTALL+=("cleanup-rn-macos") ;;
      3|*) TO_INSTALL+=("cleanup-macos-sysdata" "cleanup-rn-macos") ;;
    esac
  else
    TO_INSTALL+=("cleanup-macos-sysdata" "cleanup-rn-macos")
  fi
fi

for name in "${TO_INSTALL[@]}"; do
  src_rel="${WRAPPERS[$name]}"
  src_abs="$REPO_ROOT/$src_rel"
  if [[ ! -f "$src_abs" ]]; then
    printf 'Error: source script not found: %s\n' "$src_rel" >&2
    exit 1
  fi
  dest="$TARGET_DIR/$name"
  cat > "$dest" <<WRAP
#!/usr/bin/env bash
exec bash "$src_abs" "\$@"
WRAP
  chmod +x "$dest"
  printf '  • %s -> %s\n' "$name" "$dest"
done

if [[ ":$PATH:" != *":$TARGET_DIR:"* ]]; then
  printf '\nThe directory %s is not currently in your PATH.\n' "$TARGET_DIR"
  if $UPDATE_RC; then
    PATH_LINE="export PATH=\"$TARGET_DIR:\$PATH\""
    touch "$SHELL_RC"
    if ! grep -Fq "$PATH_LINE" "$SHELL_RC"; then
      {
        printf '\n# Added by macos-sysdata-cleanup installer\n'
        printf '%s\n' "$PATH_LINE"
      } >> "$SHELL_RC"
      printf 'Appended PATH export to %s\n' "$SHELL_RC"
    else
      printf 'PATH export already present in %s\n' "$SHELL_RC"
    fi
    printf 'Reload your shell configuration with: source %s\n' "$SHELL_RC"
  else
    printf 'Add the following line to your shell rc file manually:\n'
    printf '  export PATH="%s:$PATH"\n' "$TARGET_DIR"
  fi
else
  printf '\n%s is already on PATH.\n' "$TARGET_DIR"
fi

printf '\nAll set. Launch a new terminal session or run the wrappers directly:\n'
printf '  cleanup-macos-sysdata --dry-run\n'
printf '  cleanup-rn-macos --dry-run\n'
