#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
python3 progressive/phase-08/tools/validate_phase_08.py
(cd progressive/phase-08/WaqarPresentationCore && swift test --jobs 2 --quiet)
for stage in 02 03 04 05 06 07; do
  (cd "progressive/phase-$stage" && swift test --jobs 2 --quiet >/dev/null)
done
printf '\nWAQAR Phase 08 Linux validation passed. iOS/Xcode validation still REQUIRED.\n'
