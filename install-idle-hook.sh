#!/bin/bash
# Optional helper: wire Standby into Omarchy's automatic idle screensaver hook
# without modifying any root/system files.
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
LAUNCH_SCRIPT="$REPO_DIR/standby/launch.sh"
LOCAL_DIR="$HOME/.local"
BIN_DIR="$LOCAL_DIR/bin"
HOOK_PATH="$BIN_DIR/omarchy-launch-screensaver"

state_base_candidate="${XDG_STATE_HOME:-}"
while [[ "$state_base_candidate" == */ && "$state_base_candidate" != "/" ]]; do
  state_base_candidate="${state_base_candidate%/}"
done
if [[ "$state_base_candidate" == /* && "$state_base_candidate" != "/" ]]; then
  STATE_BASE="$state_base_candidate"
else
  STATE_BASE="$LOCAL_DIR/state"
fi
STATE_DIR="$STATE_BASE/omarchy"
CHECKSUM_FILE="$STATE_DIR/standby-idle-hook.sha256"

MARKER="# managed-by: io.github.tl-kls.standby"
BLOCK_START="# >>> io.github.tl-kls.standby >>>"
BLOCK_END="# <<< io.github.tl-kls.standby <<<"
PATH_EXPORT_LINE='export PATH="$HOME/.local/bin:$PATH"'

TMP_FILES=()
cleanup() {
  local f
  if (( ${#TMP_FILES[@]} > 0 )); then
    for f in "${TMP_FILES[@]}"; do
      [[ -n "$f" ]] && rm -f -- "$f"
    done
  fi
}
trap cleanup EXIT

shell_quote() {
  printf "'%s'" "${1//\'/\'\\\'\'}"
}

check_dir_not_unsafe() {
  local dir="$1"
  if [[ -L "$dir" ]]; then
    echo "Refusing to use symlinked directory: $dir" >&2
    exit 1
  fi
  if [[ -e "$dir" && ! -d "$dir" ]]; then
    echo "Refusing to use non-directory path: $dir" >&2
    exit 1
  fi
}

ensure_safe_dir() {
  local dir="$1"
  check_dir_not_unsafe "$dir"
  if [[ ! -d "$dir" ]]; then
    mkdir -p -- "$dir"
  fi
  if [[ ! -d "$dir" || -L "$dir" ]]; then
    echo "Directory verification failed: $dir" >&2
    exit 1
  fi
}

reject_unsafe_target_file() {
  local path="$1"
  local label="$2"
  if [[ -L "$path" ]]; then
    echo "Refusing to overwrite symlinked $label at $path." >&2
    exit 1
  fi
  if [[ -e "$path" && ! -f "$path" ]]; then
    echo "Refusing to overwrite non-regular $label at $path." >&2
    exit 1
  fi
}

generate_launcher() {
  local quoted_launch_script
  quoted_launch_script=$(shell_quote "$LAUNCH_SCRIPT")
  cat <<EOF
#!/bin/bash
$MARKER
set -euo pipefail

if [[ "\${1:-}" == "--stock" ]]; then
  shift
  exec /usr/lib/omarchy-screensaver/omarchy-screensaver "\$@"
fi

exec $quoted_launch_script "\$@"
EOF
}

is_unmodified_standby_launcher() {
  [[ -f "$HOOK_PATH" && ! -L "$HOOK_PATH" ]] || return 1
  grep -qxF "$MARKER" "$HOOK_PATH" || return 1
  local current_sha expected_sha recorded_sha=""
  current_sha=$(sha256sum -- "$HOOK_PATH" | awk '{print $1}')
  expected_sha=$(generate_launcher | sha256sum | awk '{print $1}')
  if [[ -f "$CHECKSUM_FILE" && ! -L "$CHECKSUM_FILE" ]]; then
    recorded_sha=$(awk 'NR==1 {print $1}' "$CHECKSUM_FILE" 2>/dev/null || true)
    if [[ "$recorded_sha" =~ ^[0-9a-fA-F]{64}$ && "$current_sha" == "$recorded_sha" ]]; then
      return 0
    fi
  fi
  [[ "$current_sha" == "$expected_sha" ]]
}

# Validate existing directories and targets upfront before creating or modifying anything.
check_dir_not_unsafe "$LOCAL_DIR"
check_dir_not_unsafe "$BIN_DIR"
check_dir_not_unsafe "$STATE_BASE"
check_dir_not_unsafe "$STATE_DIR"
reject_unsafe_target_file "$CHECKSUM_FILE" "checksum file"
reject_unsafe_target_file "$HOOK_PATH" "launcher"

# Refuse to overwrite an existing launcher unless it is an unmodified Standby-generated file.
if [[ -e "$HOOK_PATH" ]]; then
  if ! is_unmodified_standby_launcher; then
    echo "Refusing to overwrite existing launcher at $HOOK_PATH (custom or modified file)." >&2
    echo "Back up or remove it manually first, then re-run this script." >&2
    exit 1
  fi
fi

# Ensure verified directories exist before staging files.
ensure_safe_dir "$LOCAL_DIR"
ensure_safe_dir "$BIN_DIR"
ensure_safe_dir "$STATE_BASE"
ensure_safe_dir "$STATE_DIR"

# Stage launcher and checksum inside their verified directories, then publish atomically.
hook_tmp=$(mktemp -- "$BIN_DIR/.omarchy-launch-screensaver.tmp.XXXXXX")
TMP_FILES+=("$hook_tmp")
generate_launcher > "$hook_tmp"
chmod 0755 -- "$hook_tmp"
new_sha=$(sha256sum -- "$hook_tmp" | awk '{print $1}')

checksum_tmp=$(mktemp -- "$STATE_DIR/.standby-idle-hook.sha256.tmp.XXXXXX")
TMP_FILES+=("$checksum_tmp")
printf '%s\n' "$new_sha" > "$checksum_tmp"
chmod 0644 -- "$checksum_tmp"

reject_unsafe_target_file "$CHECKSUM_FILE" "checksum file"
reject_unsafe_target_file "$HOOK_PATH" "launcher"
mv -f -- "$hook_tmp" "$HOOK_PATH"
mv -f -- "$checksum_tmp" "$CHECKSUM_FILE"

# Add a reversible marked PATH block so ~/.local/bin precedes /usr/share/omarchy/bin
# in login and interactive Bash shells (removed cleanly by uninstall-idle-hook.sh).
for rc in "$HOME/.bash_profile" "$HOME/.bashrc"; do
  [[ -f "$rc" && ! -L "$rc" ]] || continue
  if grep -qxF "$BLOCK_START" "$rc" || grep -qxF "$BLOCK_END" "$rc"; then
    continue
  fi
  if grep -qF "$PATH_EXPORT_LINE" "$rc"; then
    continue
  fi
  rc_tmp=$(mktemp -- "${rc}.standby-install.XXXXXX")
  TMP_FILES+=("$rc_tmp")
  {
    cat -- "$rc"
    printf '\n%s\n%s\n%s\n' "$BLOCK_START" "$PATH_EXPORT_LINE" "$BLOCK_END"
  } > "$rc_tmp"
  chmod --reference="$rc" -- "$rc_tmp" 2>/dev/null || true
  if [[ -f "$rc" && ! -L "$rc" ]]; then
    mv -f -- "$rc_tmp" "$rc"
  else
    rm -f -- "$rc_tmp"
  fi
done

echo "Installed Standby idle hook at $HOOK_PATH"
echo "Run ./uninstall-idle-hook.sh anytime to remove the hook and revert PATH edits."
