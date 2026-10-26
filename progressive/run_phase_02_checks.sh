#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
printf '== Phase 01 invariants ==\n'
python3 progressive/phase_01_preflight.py
printf '== Legacy Swift foundation smoke checks ==\n'
bash research/implementation-starter/run_swift_checks.sh
printf '== Phase 02 Swift Package and XCTest ==\n'
(cd progressive/phase-02 && swift test)
printf '== All WAQAR Phase 01 + Phase 02 checks passed ==\n'
