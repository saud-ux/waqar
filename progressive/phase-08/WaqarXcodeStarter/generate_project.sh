#!/usr/bin/env bash
set -euo pipefail
if ! command -v xcodegen >/dev/null 2>&1; then
  echo 'Please install XcodeGen on macOS: brew install xcodegen' >&2
  exit 1
fi
cd "$(dirname "$0")"
xcodegen generate --spec project.yml
printf 'Created Waqar.xcodeproj. Open it in Xcode, select your Apple Developer team, and build for an iPhone Simulator.\n'
