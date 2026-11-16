#!/usr/bin/env bash
# Run the whole test suite headless. Needs Godot 4.4.x on PATH as `godot`.
set -euo pipefail
cd "$(dirname "$0")/.."
godot --headless --import >/dev/null 2>&1 || true
godot --headless -s addons/gut/gut_cmdln.gd
