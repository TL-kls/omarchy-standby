#!/bin/bash
# Remove the optional Standby idle screensaver hook and revert Standby's PATH block.
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
LAUNCH_SCRIPT="$REPO_DIR/standby/launch.sh"
HOOK_PATH="$HOME/.local/bin/omarchy-launch-screensaver"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy"
CHECKSUM_FILE="$STATE_DIR/standby-idle-hook.sha256"
MARKER="# managed-by: io.github.tl-kls.standby"
BLOCK_START="# >>> io.github.tl-kls.standby >>>"
BLOCK_END="# <<< io.github.tl-kls.standby <<<"

generate_launcher() {
  cat <<EOF
#!/bin/bash
$MARKER
set -euo pipefail

if [[ "\${1:-}" == "--stock" ]]; then
  shift
  exec /usr/lib/omarchy-screensaver/omarchy-screensaver "\$@"
fi

exec "$LAUNCH_SCRIPT" "\$@"
EOF
}

is_unmodified_standby_launcher() {
  [[ -f "$HOOK_PATH" && ! -L "$HOOK_PATH" ]] || return 1
  local current_sha expected_sha recorded_sha=""
  current_sha=$(sha256sum "$HOOK_PATH" | awk '{print $1}')
  expected_sha=$(generate_launcher | sha256sum | awk '{print $1}')
  if [[ -f "$CHECKSUM_FILE" && ! -L "$CHECKSUM_FILE" ]]; then
    recorded_sha=$(awk 'NR==1 {print $1}' "$CHECKSUM_FILE" 2>/dev/null || true)
    [[ -n "$recorded_sha" && "$current_sha" == "$recorded_sha" ]] && return 0
  fi
  [[ "$current_sha" == "$expected_sha" ]]
}

# Only delete the launcher if it is still an unmodified regular file created by Standby.
if [[ -e "$HOOK_PATH" || -L "$HOOK_PATH" ]]; then
  if is_unmodified_standby_launcher; then
    rm -f "$HOOK_PATH"
    rm -f "$CHECKSUM_FILE"
    echo "Removed Standby idle hook at $HOOK_PATH."
  else
    echo "Leaving $HOOK_PATH untouched (custom or locally modified file)." >&2
  fi
elif [[ -f "$CHECKSUM_FILE" && ! -L "$CHECKSUM_FILE" ]]; then
  rm -f "$CHECKSUM_FILE"
fi

# Revert only complete, properly paired Standby PATH blocks.
# If an opening marker has no matching closing marker, leave the file untouched.
for rc in "$HOME/.bash_profile" "$HOME/.bashrc"; do
  [[ -f "$rc" && ! -L "$rc" ]] || continue
  grep -qxF "$BLOCK_START" "$rc" || continue

  tmp=$(mktemp "${rc}.standby-uninstall.XXXXXX")
  if awk -v s="$BLOCK_START" -v e="$BLOCK_END" '
    BEGIN { in_block = 0; blocks = 0; bad = 0 }
    $0 == s {
      if (in_block) { bad = 1 }
      in_block = 1
      next
    }
    $0 == e {
      if (!in_block) { bad = 1; print; next }
      in_block = 0
      blocks++
      next
    }
    !in_block { print }
    END {
      if (in_block || bad || blocks == 0) exit 1
    }
  ' "$rc" > "$tmp"; then
    chmod --reference="$rc" "$tmp" 2>/dev/null || true
    mv "$tmp" "$rc"
    echo "Removed Standby PATH block from $rc."
  else
    rm -f "$tmp"
    echo "Leaving $rc untouched (incomplete or mismatched Standby PATH markers)." >&2
  fi
done
