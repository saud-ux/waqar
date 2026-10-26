#!/usr/bin/env bash
# Kept for the original instructions; the maintained generator is scripts/ci_generate_project.sh.
set -euo pipefail
exec bash "$(cd "$(dirname "$0")/../../.." && pwd)/scripts/ci_generate_project.sh" "$@"
