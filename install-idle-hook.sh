#!/bin/bash
# Optional helper: wire Standby into Omarchy's automatic idle screensaver hook
# without modifying any root/system files.
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
LAUNCH_SCRIPT="$REPO_DIR/standby/launch.sh"
HOOK_PATH="$HOME/.local/bin/omarchy-launch-screensaver"
MARKER="# managed-by: io.github.tl-kls.standby"
BLOCK_START="# >>> io.github.tl-kls.standby >>>"
BLOCK_END="# <<< io.github.tl-kls.standby <<<"

# Refuse to overwrite an existing launcher unless it is a regular file managed by Standby.
if [[ -e "$HOOK_PATH" || -L "$HOOK_PATH" ]]; then
  if [[ -L "$HOOK_PATH" || ! -f "$HOOK_PATH" ]] || ! grep -qxF "$MARKER" "$HOOK_PATH"; then
    echo "Refusing to overwrite existing launcher at $HOOK_PATH (not managed by Standby)." >&2
    echo "Back up or remove it manually first, then re-run this script." >&2
    exit 1
  fi
fi

mkdir -p "$HOME/.local/bin"
cat > "$HOOK_PATH" <<EOF
#!/bin/bash
$MARKER
set -euo pipefail

if [[ "\${1:-}" == "--stock" ]]; then
  shift
  exec /usr/lib/omarchy-screensaver/omarchy-screensaver "\$@"
fi

exec "$LAUNCH_SCRIPT" "\$@"
EOF
chmod +x "$HOOK_PATH"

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
