# Visual asset integration instructions (Claude Code)

The owner has FINALLY APPROVED the name **وقار | WAQAR** and icon **C LIGHT** (light ivory + two layered arches; the owner removed the diamond on 2026-12-20). Preserve selected historical UI layouts; older references labeled سكينة are prototypes, not current branding.

## Drop-in asset

Copy the single directory `ready-for-xcode/Assets.xcassets/AppIcon.appiconset/` into the **real iOS target's** asset catalog, *merging* catalogs. `Contents.json` refers to `Waqar-AppIcon-1024.png`. Set ASSETCATALOG_COMPILER_APPICON_NAME / General > App Icons Source to `AppIcon` where required. Opaque square PNG at 1024x1024; **DO NOT pre-round corners** (Apple applies the shape at runtime). For later dark/tinted appearances, only add verified user-approved compatible variants, not invented replacements.

The final icon source is editable: `branding/Waqar_C_Light_APPROVED.svg` (duplicate at `editable/Waqar_C_Light_APPROVED.svg`). You can regenerate the PNG using a compatible SVG renderer when adjustments are explicitly approved. Do not ship the design reference poster itself as the App Store icon.

## Editable design primitives

- `05_DESIGN_TOKENS.json`: machine-readable approved colors, layout sizes, feature names, icon selection.
- `editable/WaqarPalette.swift`: optional helper showing SwiftUI colors and a reusable card view.
- `ui-references/`: static supplemental developer visual guides; not application code.
- `ui-references/*.png`: cropped source screenshots and annotated / supplementary static composition guides. They are visual refs only and should be translated into native SwiftUI views. Do **not** embed full screenshots as a fake app UI.

## Precedence rule

When numeric tokens, third-party renders and the user's original two images differ, **colors = user image #1, home composition = user image #2**. `03_QURAN_ADHKAR_APPROVED_OPTION_1.png` sets Quran/Adhkar style. The owner also approved prayer and qibla board. Supplemental guide screens cannot overrule those approved references.

## Content and legal check

AI-rendered sample prayer times, Quran verses, hadith, mosque names, date alignments and progress counters are not authoritative. Do not OCR or paste them into production data. Source and verify the religious texts and prayer calculation; keep content manifest/license evidence. Confirm name/trademark and Apple platform permissions separately before release.

Apple authoritative pages: https://developer.apple.com/design/human-interface-guidelines/app-icons/ and https://developer.apple.com/documentation/xcode/configuring-your-app-icon.
