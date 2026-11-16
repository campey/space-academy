#!/usr/bin/env bash
# Build a debug-signed Android APK for sideloading: builds/meerkit-space-academy-debug.apk
# One-off setup (see README): Godot 4.4.1 + its export templates, JDK 17+, the Android SDK
# (platform-tools, build-tools;35.0.1, platforms;android-35), and a debug keystore, all
# configured in Godot's Editor Settings (export/android/*).
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p builds
godot --headless --import >/dev/null 2>&1 || true
godot --headless --export-debug "Android debug" builds/meerkit-space-academy-debug.apk
ls -la builds/meerkit-space-academy-debug.apk
