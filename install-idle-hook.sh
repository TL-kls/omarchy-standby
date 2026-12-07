#!/bin/bash
# Optional helper: wire Standby into Omarchy's automatic idle screensaver hook
# without modifying any root/system files.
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

# Refuse to overwrite an existing launcher unless it is an unmodified Standby-generated file.
if [[ -e "$HOOK_PATH" || -L "$HOOK_PATH" ]]; then
  if ! is_unmodified_standby_launcher; then
    echo "Refusing to overwrite existing launcher at $HOOK_PATH (custom or modified file)." >&2
    echo "Back up or remove it manually first, then re-run this script." >&2
    exit 1
  fi
fi

mkdir -p "$HOME/.local/bin" "$STATE_DIR"
generate_launcher > "$HOOK_PATH"
chmod +x "$HOOK_PATH"
sha256sum "$HOOK_PATH" | awk '{print $1}' > "$CHECKSUM_FILE"

# Add a reversible marked PATH block so ~/.local/bin precedes /usr/share/omarchy/bin
# in login and interactive Bash shells (removed cleanly by uninstall-idle-hook.sh).
for rc in "$HOME/.bash_profile" "$HOME/.bashrc"; do
  [[ -f "$rc" && ! -L "$rc" ]] || continue
  if grep -qxF "$BLOCK_START" "$rc"; then
    continue
  fi
  if grep -qF 'export PATH="$HOME/.local/bin:$PATH"' "$rc"; then
    continue
  fi
  printf '\n%s\nexport PATH="$HOME/.local/bin:$PATH"\n%s\n' "$BLOCK_START" "$BLOCK_END" >> "$rc"
done

echo "Installed Standby idle hook at $HOOK_PATH"
echo "Run ./uninstall-idle-hook.sh anytime to remove the hook and revert PATH edits."
