# Phase 05 engineering handoff — WAQAR

Implement the Hafs offline-Quran integration WITHOUT inventing any verse, without replacing the user-approved Mushaf UI, and without adding network requirements.

1. Download the exact KFGQPC Hafs Unicode **developer dataset** from https://qurancomplex.gov.sa/quran-dev/ (published version currently displayed as 15.0) and verify the ZIP checksum shown on the source page. Use the appropriate CSV/JSON export. The data is **NOT** included in this pack: the build environment could not fetch it.
2. Use `tools/import_official_hafs.py` to validate source rows: 114 surahs, 6236 verses, 604 pages, 30 ajza, per-surah ayah limits, no duplicate or missing keys, page and ayah ordering. It creates a read-only-ready `waqar_hafs.sqlite` with separate untouched Uthmani display text and imlaei searchable text.
3. Rights signoff is distinct from technical validation. Keep the production gate closed until clearance and record the evidence in `data/APPROVAL_TEMPLATE.json`. Never grant release because tests alone passed.
4. Integrate `Sources/WaqarQuranCore` as Swift Package; copy approved database into iOS app bundle, never into iCloud as mutable Quran text; users' reading state lives in Phase 02, not the database.
5. UI: Madinah page mode must be clearly distinguished from adaptive reflow mode. Page numbers are not an exact facsimile of page layout; verify fonts/page rendering on an iPhone device and handle Unicode grapheme clusters.
6. Full-search normalized only on index; NEVER change canonical Uthmani display strings. Use prepared statements and read-only SQLite connection.
7. Check Swift and Python tests, then real Xcode/iPhone integration and accessibility. Preserve owner-approved C Light icon, notifications, Quran screens, five reciters, Widgets requirements. Do not proceed to phase 06 without owner's instruction.

Known TODOs: official archive direct retrieval; checksum; exact licensing proof; source field mapping if changed; review Mushaf typography; tafsir separately (do not silently bundle Saadi/Ibn Kathir).
