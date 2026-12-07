#!/bin/bash
# Remove the optional Standby idle screensaver hook and revert Standby's PATH block.
set -euo pipefail

HOOK_PATH="$HOME/.local/bin/omarchy-launch-screensaver"
MARKER="# managed-by: io.github.tl-kls.standby"
BLOCK_START="# >>> io.github.tl-kls.standby >>>"
BLOCK_END="# <<< io.github.tl-kls.standby <<<"

# Only delete the launcher if it is still the regular file created by Standby.
if [[ -e "$HOOK_PATH" || -L "$HOOK_PATH" ]]; then
  if [[ -f "$HOOK_PATH" && ! -L "$HOOK_PATH" ]] && grep -qxF "$MARKER" "$HOOK_PATH"; then
    rm -f "$HOOK_PATH"
    echo "Removed Standby idle hook at $HOOK_PATH."
  else
    echo "Leaving $HOOK_PATH untouched (not managed by Standby)." >&2
  fi
fi

# Revert only the marked PATH block added by install-idle-hook.sh.
for rc in "$HOME/.bash_profile" "$HOME/.bashrc"; do
  [[ -f "$rc" && ! -L "$rc" ]] || continue
  grep -qxF "$BLOCK_START" "$rc" || continue
  tmp=$(mktemp "${rc}.standby-uninstall.XXXXXX")
  awk -v s="$BLOCK_START" -v e="$BLOCK_END" '
    $0 == s { skip = 1; next }
    $0 == e { skip = 0; next }
    !skip { print }
  ' "$rc" > "$tmp"
  chmod --reference="$rc" "$tmp" 2>/dev/null || true
  mv "$tmp" "$rc"
  echo "Removed Standby PATH block from $rc."
done
