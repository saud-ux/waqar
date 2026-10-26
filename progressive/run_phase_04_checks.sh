#!/usr/bin/env bash
set -euo pipefail
R="$(cd "$(dirname "$0")" && pwd)"
python3 "$R/phase-04/tools/check_adhkar_data.py"
(cd "$R/phase-04" && swift test --disable-sandbox --jobs 2)
