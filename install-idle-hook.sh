#!/bin/bash
# Optional helper: wire Standby into Omarchy's automatic idle screensaver hook
# without modifying any root/system files.
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
LAUNCH_SCRIPT="$REPO_DIR/standby/launch.sh"

mkdir -p "$HOME/.local/bin"
cat > "$HOME/.local/bin/omarchy-launch-screensaver" <<EOF
#!/bin/bash
set -euo pipefail

if [[ "\${1:-}" == "--stock" ]]; then
  shift
  exec /usr/lib/omarchy-screensaver/omarchy-screensaver "\$@"
fi

exec "$LAUNCH_SCRIPT" "\$@"
EOF
chmod +x "$HOME/.local/bin/omarchy-launch-screensaver"

# Ensure ~/.local/bin precedes /usr/share/omarchy/bin in login and interactive shells
for rc in "$HOME/.bash_profile" "$HOME/.bashrc"; do
  if [[ -f "$rc" ]] && ! grep -qF 'export PATH="$HOME/.local/bin:$PATH"' "$rc"; then
    printf '\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$rc"
  fi
done

echo "Installed Standby idle hook at ~/.local/bin/omarchy-launch-screensaver"
echo "Run ./uninstall-idle-hook.sh anytime to restore Omarchy's default screensaver."
