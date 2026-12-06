#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

force=0
start_scene=""

while (( $# > 0 )); do
  case "$1" in
    force|--force) force=1 ;;
    --scene)
      if [[ -n "${2:-}" && "${2:-}" =~ ^[0-4]$ ]]; then
        start_scene="$2"
        shift
      fi
      ;;
  esac
  shift
done

# Respect Omarchy's screensaver toggle unless launched manually/forced.
if (( ! force )) && command -v omarchy-toggle-enabled >/dev/null 2>&1; then
  if omarchy-toggle-enabled screensaver-off; then
    exit 0
  fi
fi

# Prevent duplicate instances if Standby is already running.
if pgrep -f "[q]uickshell.*$SCRIPT_DIR" >/dev/null 2>&1; then
  exit 0
fi

if [[ -n "$start_scene" ]]; then
  export STANDBY_START_SCENE="$start_scene"
fi

exec quickshell -p "$SCRIPT_DIR"
