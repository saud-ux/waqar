#!/usr/bin/env bash
# Deterministically generate the WAQAR Xcode project with XcodeGen on macOS.
#
# Usage (from anywhere):  bash scripts/ci_generate_project.sh
# Optional environment:
#   APPLE_TEAM_ID      Apple Developer Team ID (GitHub variable). Empty is fine for
#                      unsigned simulator builds. Never pass signing secrets here.
#   XCODEGEN_BIN       Use this xcodegen binary instead of the pinned download.
#
# Exits non-zero on any missing path, tool, checksum mismatch or generation failure.
set -euo pipefail

XCODEGEN_VERSION="2.46.0"
XCODEGEN_SHA256="4d9e34b62172d645eed6457cac13fc222569974098ef4ee9c3368bedf0196806"  # xcodegen.zip, GitHub release asset digest
XCODEGEN_URL="https://github.com/yonaskolb/XcodeGen/releases/download/${XCODEGEN_VERSION}/xcodegen.zip"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_DIR="$ROOT/progressive/phase-08/WaqarXcodeStarter"
PROJECT="$PROJECT_DIR/Waqar.xcodeproj"
TOOLS_DIR="$ROOT/build/tools"

fail() { echo "::error::$*" >&2; exit 1; }
section() { printf '\n== %s ==\n' "$*"; }

section "Host"
[[ "$(uname -s)" == "Darwin" ]] || fail "This script must run on macOS (found $(uname -s))."
sw_vers

section "Xcode"
command -v xcodebuild >/dev/null || fail "xcodebuild not found. Install or select Xcode."
xcode-select -p
xcodebuild -version
xcrun swift --version

section "Required paths"
required=(
  "$PROJECT_DIR/project.yml"
  "$PROJECT_DIR/App"
  "$PROJECT_DIR/App/WaqarApp.swift"
  "$PROJECT_DIR/App/Info.plist"
  "$PROJECT_DIR/App/Waqar.entitlements"
  "$PROJECT_DIR/App/PrivacyInfo.xcprivacy"
  "$PROJECT_DIR/App/Assets.xcassets/AppIcon.appiconset/Contents.json"
  "$PROJECT_DIR/App/Assets.xcassets/AppIcon.appiconset/Waqar-AppIcon-1024.png"
  "$PROJECT_DIR/Widgets"
  "$PROJECT_DIR/Widgets/WaqarWidgets.swift"
  "$PROJECT_DIR/Widgets/WaqarWidgetViews.swift"
  "$PROJECT_DIR/Widgets/Info.plist"
  "$PROJECT_DIR/Widgets/WaqarWidgets.entitlements"
  "$PROJECT_DIR/Widgets/PrivacyInfo.xcprivacy"
  "$PROJECT_DIR/App/Resources/Quran/waqar_hafs.sqlite"
  "$PROJECT_DIR/App/Resources/Quran/kfgqpc_hafs_v30.ttf"
  "$PROJECT_DIR/App/Resources/Audio/mp3quran_approved_reciters_snapshot.json"
  "$PROJECT_DIR/App/Resources/Cities/waqar_cities.json"
  "$PROJECT_DIR/AppTests/Fixtures/umq_kacst_reference_2026.csv"
  "$PROJECT_DIR/AppTests"
  "$PROJECT_DIR/AppUITests"
  "$ROOT/config/WAQAR_NOTIFICATION_COPY_AR.json"
  "$ROOT/progressive/phase-02/Package.swift"
  "$ROOT/progressive/phase-07/Package.swift"
  "$ROOT/progressive/phase-08/WaqarPresentationCore/Package.swift"
  "$ROOT/progressive/phase-08/WaqarWords/Package.swift"
)
missing=0
for path in "${required[@]}"; do
  if [[ -e "$path" ]]; then echo "ok      ${path#"$ROOT"/}"; else echo "MISSING ${path#"$ROOT"/}"; missing=1; fi
done
[[ $missing -eq 0 ]] || fail "Required project paths are missing (see above)."
for plist in App/Info.plist Widgets/Info.plist App/Waqar.entitlements Widgets/WaqarWidgets.entitlements \
             App/PrivacyInfo.xcprivacy Widgets/PrivacyInfo.xcprivacy; do
  plutil -lint "$PROJECT_DIR/$plist" >/dev/null || fail "Invalid property list: $plist"
done
echo "property lists: valid"

section "Local Swift packages"
for pkg in progressive/phase-02 progressive/phase-07 progressive/phase-08/WaqarPresentationCore progressive/phase-08/WaqarWords; do
  name=$(cd "$ROOT/$pkg" && xcrun swift package dump-package | /usr/bin/python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["name"], [p["name"] for p in d["products"]])') \
    || fail "Cannot read Swift package manifest: $pkg"
  echo "$pkg -> $name"
done

section "XcodeGen"
if [[ -n "${XCODEGEN_BIN:-}" ]]; then
  XCODEGEN="$XCODEGEN_BIN"
else
  XCODEGEN="$TOOLS_DIR/xcodegen/bin/xcodegen"
  if [[ ! -x "$XCODEGEN" ]]; then
    mkdir -p "$TOOLS_DIR"
    curl -fsSL --retry 3 -o "$TOOLS_DIR/xcodegen.zip" "$XCODEGEN_URL" || fail "Download failed: $XCODEGEN_URL"
    echo "$XCODEGEN_SHA256  $TOOLS_DIR/xcodegen.zip" | shasum -a 256 -c - || fail "XcodeGen checksum mismatch."
    unzip -q -o "$TOOLS_DIR/xcodegen.zip" -d "$TOOLS_DIR"
  fi
fi
[[ -x "$XCODEGEN" ]] || fail "xcodegen binary not executable: $XCODEGEN"
installed="$("$XCODEGEN" --version | awk '{print $NF}')"
echo "xcodegen $installed"
[[ -n "${XCODEGEN_BIN:-}" || "$installed" == "$XCODEGEN_VERSION" ]] || fail "Expected XcodeGen $XCODEGEN_VERSION, got $installed."

section "Generate"
export WAQAR_DEVELOPMENT_TEAM="${APPLE_TEAM_ID:-}"
if [[ -n "$WAQAR_DEVELOPMENT_TEAM" ]]; then echo "development team: set (from APPLE_TEAM_ID)"; else echo "development team: not set (unsigned builds only)"; fi
(cd "$PROJECT_DIR" && "$XCODEGEN" generate --spec project.yml) || fail "XcodeGen generation failed."
[[ -f "$PROJECT/project.pbxproj" ]] || fail "Generation produced no $PROJECT/project.pbxproj"

section "Metadata not rewritten by generation"
if git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git -C "$ROOT" diff --exit-code -- \
    "$PROJECT_DIR/App/Info.plist" "$PROJECT_DIR/Widgets/Info.plist" \
    "$PROJECT_DIR/App/Waqar.entitlements" "$PROJECT_DIR/Widgets/WaqarWidgets.entitlements" \
    || fail "XcodeGen modified a checked-in Info.plist or entitlements file."
  echo "Info.plist and entitlements unchanged"
fi

section "Targets and schemes"
list="$(xcodebuild -list -project "$PROJECT")"
echo "$list"
for target in Waqar WaqarWidgets WaqarTests WaqarUITests; do
  echo "$list" | awk '/Targets:/{f=1;next} /^$/{f=0} f' | grep -qx "[[:space:]]*$target" || fail "Target '$target' missing from generated project."
done
echo "$list" | awk '/Schemes:/{f=1;next} f' | grep -qx "[[:space:]]*Waqar" || fail "Scheme 'Waqar' missing from generated project."
grep -q 'com.saudux.waqar.widgets' "$PROJECT/project.pbxproj" || fail "Widget bundle identifier missing from project."
grep -q 'PRODUCT_BUNDLE_IDENTIFIER = com.saudux.waqar;' "$PROJECT/project.pbxproj" || fail "App bundle identifier missing from project."
if grep -q 'com\.example' "$PROJECT/project.pbxproj"; then fail "Placeholder com.example identifier found in generated project."; fi

printf '\nGenerated %s\n' "${PROJECT#"$ROOT"/}"
