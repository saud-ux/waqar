#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
printf '== Phases 01-02 baseline ==\n'
bash progressive/run_phase_02_checks.sh
printf '== Phase 03 Swift catalog and rights gate ==\n'
(cd progressive/phase-03 && swift test)
printf '== Phase 03 metadata/asset invariant checks ==\n'
python3 progressive/phase_03_preflight.py
printf '== WAQAR Phase 01-03 checks passed ==\n'
