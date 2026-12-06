#!/bin/bash
# Remove the optional Standby idle screensaver hook and restore Omarchy's default.
set -euo pipefail

rm -f "$HOME/.local/bin/omarchy-launch-screensaver"
echo "Removed ~/.local/bin/omarchy-launch-screensaver. Omarchy's default screensaver is active again."
