#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
export CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache"
./scripts/build.sh
swiftc -parse-as-library -I .build/release \
  Sources/Clicker/PointerOverlay.swift Sources/Clicker/Display.swift Sources/Clicker/ClickEngine.swift Sources/Clicker/OverlayController.swift \
  Sources/Clicker/TargetListView.swift Sources/Clicker/AppRelease.swift Sources/Clicker/UpgradeView.swift Sources/Clicker/PreferencesView.swift Sources/Clicker/NumberRow.swift \
  Sources/Clicker/PermissionGuide.swift Sources/Clicker/MainView.swift Sources/Clicker/PointEditor.swift \
  Sources/Clicker/Preferences.swift Sources/Clicker/ClickerTheme.swift scripts/render-preview.swift \
  .build/release/ClickerCore.build/*.swift.o -o .build/render-preview
.build/render-preview docs/previews
