# WAQAR — Release gate matrix

Two distinct targets:
- **Internal TestFlight beta (Phase 10):** owner and invited internal testers only. Content gates may stay closed (D9) if the app says so honestly.
- **Public App Store release:** not planned in this delivery. It needs a separate, explicit owner decision.

Legend: ✅ met · ⏳ open · 🔒 gated on content/rights · — not required

| Gate | Evidence required | Internal beta | Public release | Current status (Phase 01) |
|---|---|---|---|---|
| Protected assets unchanged | `scripts/check_repo_hygiene.py` 38/38 disk + index | required | required | ✅ |
| 10 notification texts verbatim | hygiene script 20/20 + Swift tests | required | required | ✅ (static); Swift tests pending P03 |
| No secrets in repo | hygiene secret scan | required | required | ✅ |
| Real bundle/team/App Group IDs in project | `project.yml`, entitlements, hygiene gate | required | required | ✅ P02 (Apple registration of widget ID + App Group still ⏳ P07/P08) |
| XcodeGen generation on macOS runner | Actions run URL | required | required | ✅ P02: [run 40365283229](https://github.com/saud-ux/waqar/actions/runs/40365283229) (XcodeGen 2.46.0) |
| App + widget simulator build green | Actions run URL, Xcode version | required | required | ✅ unsigned Debug, Xcode 26.6, 0 errors (P02 run). Release config + CI on every PR ⏳ P03 |
| Swift package tests (152) green on runner | Actions run URL + counts | required | required | ⏳ P03 |
| 5 tabs, persistence, Arabic RTL tests | simulator tests | required | required | ⏳ P04 |
| Prayer times vs official Saudi tables | comparison table, several cities/dates | required | required | ⏳ P06 |
| Manual city (KSA + GCC + international, offline search) + worldwide GPS | tests + dataset licence record | required | required | ⏳ P06 |
| Notification scheduling (limit, dedupe, TZ change) | unit + simulator tests | required | required | ⏳ P06 |
| 10 widgets build, App Group data sharing | simulator + signing check | required | required | ⏳ P07 |
| Distribution cert + 2 profiles, `ASC_PRIVATE_KEY` | secret names present (values never shown) | required | required | ⏳ P08 |
| Privacy manifest + export compliance answer | files + ASC fields | required | required | ⏳ P08–P10 |
| Signed archive / IPA with embedded widget | Actions run + `codesign` verification | required | required | ⏳ P09 |
| Upload processed, available to internal testers | ASC build number | required | required | ⏳ P10 (owner approval needed) |
| Real-device checks (permissions, travel, notifications, widgets) | owner device report | required | required | ⏳ P10/P12 |
| Official Qur'an text imported and verified | checksum, 114/6236/604/30 checks, permission | 🔒 hidden in beta | required | 🔒 G1 |
| Adhkar texts reviewed and licensed | reviewer signoff, rights | 🔒 hidden in beta | required | 🔒 G2 |
| Recitation audio rights per operation | rights records | 🔒 hidden in beta | required if offered | 🔒 G3 |
| Adhan recordings rights | rights records | 🔒 system sound in beta | required if offered | 🔒 G4 |
| City dataset licence/attribution | source record | required | required | ⏳ G5 / P06 |
| Privacy policy, App Privacy labels, screenshots, review notes | ASC | — | required | ⏳ P12 checklist |
| Name/trademark check for "وقار" | owner/legal | — | required | ⏳ owner |
