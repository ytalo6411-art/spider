#!/usr/bin/env bash
# Launch Umbra with the OpenGL Compatibility renderer (Intel HD 4400 class GPUs).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

GODOT_BIN="${GODOT:-}"
if [[ -z "$GODOT_BIN" ]]; then
  for c in godot4 godot Godot_v4.3-stable_linux.x86_64 Godot_v4.4-stable_linux.x86_64; do
    if command -v "$c" >/dev/null 2>&1; then
      GODOT_BIN="$(command -v "$c")"
      break
    fi
  done
fi
if [[ -z "$GODOT_BIN" ]]; then
  echo "Godot 4.3+ not found. Install it from https://godotengine.org or Flatpak:"
  echo "  flatpak install flathub org.godotengine.Godot"
  echo "Then run:  GODOT=godot4 ./run.sh"
  echo "Or:        flatpak run org.godotengine.Godot --path \"$ROOT\" --rendering-method gl_compatibility"
  exit 1
fi

SESSION="${XDG_SESSION_TYPE:-unknown}"
echo "Umbra  |  Godot: $GODOT_BIN  |  session: $SESSION  |  renderer: gl_compatibility"
if [[ "$SESSION" == "wayland" ]]; then
  echo "Wayland detected. If the spider sits in an opaque box, open the menu (right-click / F1) and disable overlay."
fi
exec "$GODOT_BIN" --path "$ROOT" --rendering-method gl_compatibility "$@"
