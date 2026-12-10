#!/bin/bash
# Remove the optional Standby idle screensaver hook and revert Standby's PATH block.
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

is_safe_existing_dir() {
  local dir="$1"
  [[ -d "$dir" && ! -L "$dir" ]]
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
  if is_safe_existing_dir "$STATE_BASE" && is_safe_existing_dir "$STATE_DIR" && [[ -f "$CHECKSUM_FILE" && ! -L "$CHECKSUM_FILE" ]]; then
    recorded_sha=$(awk 'NR==1 {print $1}' "$CHECKSUM_FILE" 2>/dev/null || true)
    if [[ "$recorded_sha" =~ ^[0-9a-fA-F]{64}$ && "$current_sha" == "$recorded_sha" ]]; then
      return 0
    fi
  fi
  [[ "$current_sha" == "$expected_sha" ]]
}

remove_checksum_if_safe() {
  if ! is_safe_existing_dir "$STATE_BASE" || ! is_safe_existing_dir "$STATE_DIR"; then
    if [[ -L "$STATE_BASE" || -L "$STATE_DIR" ]]; then
      echo "Leaving checksum directory untouched (symlinked directory)." >&2
    fi
    return
  fi
  if [[ -L "$CHECKSUM_FILE" ]] || { [[ -e "$CHECKSUM_FILE" && ! -f "$CHECKSUM_FILE" ]]; }; then
    echo "Leaving $CHECKSUM_FILE untouched (symlink or non-regular file)." >&2
    return
  fi
  if [[ -f "$CHECKSUM_FILE" && ! -L "$CHECKSUM_FILE" ]]; then
    rm -f -- "$CHECKSUM_FILE"
  fi
}

# Only delete the launcher if it is still an unmodified regular file created by Standby.
if [[ -L "$LOCAL_DIR" || -L "$BIN_DIR" ]]; then
  echo "Leaving $HOOK_PATH untouched (symlinked bin directory)." >&2
elif [[ -e "$HOOK_PATH" || -L "$HOOK_PATH" ]]; then
  if is_unmodified_standby_launcher; then
    rm -f -- "$HOOK_PATH"
    remove_checksum_if_safe
    echo "Removed Standby idle hook at $HOOK_PATH."
  else
    echo "Leaving $HOOK_PATH untouched (custom, symlinked, or locally modified file)." >&2
  fi
else
  remove_checksum_if_safe
fi

# Revert only complete, properly paired, unmodified Standby PATH blocks.
# If markers are incomplete/mismatched or lines inside the block were edited, leave the file untouched.
for rc in "$HOME/.bash_profile" "$HOME/.bashrc"; do
  [[ -f "$rc" && ! -L "$rc" ]] || continue
  grep -qxF "$BLOCK_START" "$rc" || continue

  tmp=$(mktemp -- "${rc}.standby-uninstall.XXXXXX")
  TMP_FILES+=("$tmp")
  if BLOCK_START="$BLOCK_START" BLOCK_END="$BLOCK_END" PATH_EXPORT_LINE="$PATH_EXPORT_LINE" awk '
    BEGIN {
      s = ENVIRON["BLOCK_START"]
      e = ENVIRON["BLOCK_END"]
      p = ENVIRON["PATH_EXPORT_LINE"]
      in_block = 0
      blocks = 0
      bad = 0
      block_lines = 0
    }
    $0 == s {
      if (in_block) { bad = 1 }
      in_block = 1
      block_lines = 0
      next
    }
    $0 == e {
      if (!in_block || block_lines != 1) { bad = 1; print; next }
      in_block = 0
      blocks++
      next
    }
    in_block {
      if ($0 != p) { bad = 1 }
      block_lines++
      next
    }
    { print }
    END {
      if (in_block || bad || blocks == 0) exit 1
    }
  ' "$rc" > "$tmp"; then
    chmod --reference="$rc" -- "$tmp" 2>/dev/null || true
    if [[ -f "$rc" && ! -L "$rc" ]]; then
      mv -f -- "$tmp" "$rc"
      echo "Removed Standby PATH block from $rc."
    else
      rm -f -- "$tmp"
      echo "Leaving $rc untouched (changed to symlink or non-regular file)." >&2
    fi
  else
    rm -f -- "$tmp"
    echo "Leaving $rc untouched (incomplete, mismatched, or modified Standby PATH markers)." >&2
  fi
done
