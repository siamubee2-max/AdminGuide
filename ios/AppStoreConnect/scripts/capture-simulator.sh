#!/usr/bin/env bash
# Ouvre le simulateur et capture des screenshots réels MonAdmin (XCUITest).
set -euo pipefail

MONADMIN="/Volumes/EVO/AdminGuide/ios/MonAdmin"
BASE="/Volumes/EVO/AdminGuide/ios/AppStoreConnect/screenshots"
ASC="$BASE/fr-FR"

cd "$MONADMIN"
xcodegen generate
open -a Simulator

run_capture() {
  local set=$1
  local udid=$2
  local label=$3
  local test=$4
  echo ""
  echo "▶ $set — $label ($udid)"
  xcrun simctl shutdown all 2>/dev/null || true
  sleep 2
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b 2>/dev/null || sleep 3
  rm -rf "$BASE/simulator/fr-FR/$set"
  mkdir -p "$BASE/simulator/fr-FR/$set"
  xcodebuild test \
    -project MonAdmin.xcodeproj \
    -scheme MonAdmin \
    -destination "platform=iOS Simulator,id=${udid}" \
    -only-testing:"MonAdminScreenshotTests/MonAdminScreenshotTests/${test}" \
    || echo "⚠ Échec captures $set (voir logs xcodebuild)"
}

run_capture "iphone-6.9" "79390241-6BDF-4ECE-8476-2F752B22A073" "iPhone 17 Pro Max" "testScreenshots_iPhone69"
run_capture "iphone-6.7" "5A985AEC-5213-45C8-B3FE-6B465758F0AE" "iPhone 17" "testScreenshots_iPhone67"
run_capture "ipad-13" "D4F80A8E-67A5-48F3-8DFC-2AF6DAA687E8" "iPad Pro 13-inch (M5)" "testScreenshots_iPad13"

for set in iphone-6.7 iphone-6.9 ipad-13; do
  src="$BASE/simulator/fr-FR/$set"
  dst="$ASC/$set"
  mkdir -p "$dst"
  if [[ -d "$src" ]] && ls "$src"/*.png &>/dev/null; then
    cp -f "$src"/*.png "$dst/"
    echo "✓ Copié vers $dst"
    sips -g pixelWidth -g pixelHeight "$dst/01-accueil.png" | rg "pixel"
  else
    echo "✗ Manquant: $src"
  fi
done
