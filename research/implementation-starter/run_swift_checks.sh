#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
ROOT="$(cd ../.. && pwd)"
BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT
swiftc WaqarNotificationRenderer.swift WaqarDailyState.swift WaqarImplementationTests.swift -o "$BUILD/logic"
"$BUILD/logic" "$ROOT"
swiftc ../starter-code/MP3QuranCatalogModels.swift MP3QuranCatalogRepository.swift -emit-library -o "$BUILD/libWaqarCatalog.so"
swiftc ../starter-code/MP3QuranCatalogModels.swift ../starter-code/MP3QuranCatalogModelTests.swift -o "$BUILD/catalog"
"$BUILD/catalog" ../starter-code/catalog_fixture.json
swiftc WaqarAudioRightsGate.swift WaqarLocationDecision.swift WaqarAudioAndLocationTests.swift -o "$BUILD/rights-location"
"$BUILD/rights-location"
python3 ../tools/waqar_preflight.py
