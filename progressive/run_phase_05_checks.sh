#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 progressive/phase-05/tools/test_import.py
python3 progressive/phase-05/tools/check_no_quran_db.py
(cd progressive/phase-05 && swift test --jobs 2)
python3 progressive/phase_01_preflight.py
