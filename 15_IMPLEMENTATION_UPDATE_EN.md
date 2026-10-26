# Final owner decisions — implementation requirements (October 26, 2026)

PRIORITY: This file plus `config/WAQAR_APPROVED_DECISIONS.json` and `config/WAQAR_NOTIFICATION_COPY_AR.json` override older prose where inconsistent. All previous layouts/colors/images and the **C Light** icon remain locked.

**Selected Quran reciters (exact owner-given Arabic spelling):** ياسر الدوسري; عمر بن ضياء; هزاع البلوشي; ماهر المعيقلي; عبدالله البعيجان. Preserve the named list; verify each recording's identity, completeness, license, and redistribution/streaming permissions. If a name or catalog entry is ambiguous, flag it as unresolved instead of inventing a reciter/recording. Selected **adhan voices separately**: ناصر القطامي; ياسر الدوسري. Notification sounds must respect current iOS format/duration rules, and full adhan is only in-app when authorized and legal.

**Quran resume**: persist last surah ID, ayah ID, canonical page, and stable verse/scroll anchor; allow several independent bookmarks. Prefer re-anchoring to the verse after font/orientation changes instead of persisting invalid pixel offsets. **Khatma**: increment completion only from user-confirmed actions (with undo); scrolling alone is not completion.

**Adhkar counters**: reset each morning/evening category automatically at the boundary of the user's local calendar day (with robust midnight/timezone transitions); keep historical dated daily progress records and do not erase them on reset.

**Travel/location/permissions**: first display the approved HOME SCREEN, not an onboarding gate. After entry, a small non-blocking explanation lets people choose location during use, an Always-authorization path, or a manual city. iOS typically requires progressive When-in-Use to Always escalation and can defer or decline Always; NEVER promise a one-shot OS prompt with both choices. Respect authorized scopes:
- While Using: check location on app open / return-to-foreground and as the user uses the app; if city/timezone changes recompute prayer times and refresh app/widget/notifications.
- Always: when *actually granted*, employ energy-efficient significant-change/appropriate background location observation and recompute/reschedule when callbacks actually arrive. The OS may throttle, pause or defer updates; handle failures and stale-location warnings.
- Denied/manual: manual city always works; no location permission is required for Quran/adhkar and manually selected city's prayer times.
- Provide proper purpose strings, permissions guidance, energy/privacy minimization, no constant precise GPS tracking, no server upload of travel history.

**Prayer completion tracking**: only a user-toggle for performed/not-yet-recorded per prayer; no punctuality, jama'ah, score or judgment. **Offline**: verified bundled basic Quran/adhkar/calculation data; audio recitations downloadable optionally with storage accounting/delete/rights checks. **Apple Developer**: owner says they hold a certificate/developer account. Do not assume active App Store Program membership, signing team or successful publishing until verified.

**Notifications**: render EXACT Arabic titles/bodies from `config/WAQAR_NOTIFICATION_COPY_AR.json`; do not revert to the old “روحاني ولطيف” notification set. Mandatory owner-approved Iqama title `إقامة صلاة {prayer_name}` and body `حان موعد الإقامة، الصلاة الصلاة.` Do not put `حسب إعداداتك` or `وفق إعداداتك` in the delivered Iqama push text (it is implementation metadata only). Replacement placeholders: {prayer_name}, {city_name}, {time_remaining}, {surah_name}, {page_num}. Unit-bearing Arabic duration strings with singular/dual/plural and properly formatted city/surah names, and graceful no-history/no-location fallback. Notification scheduling must respect opt-in per category, OS authorization, offline prayer calculation, recurring date/day transitions, pending-request limits, timezone/travel changes and per-prayer manual Iqama.

**QA acceptance cases**:
1. Close/open Quran at ayah N in surah S; resume exact ayah and page; bookmarks remain intact after changing text size.
2. Swipe past pages without confirmation -> no khatma progress; confirm and undo -> exact changes.
3. Complete morning adhkar, cross midnight while app closed, reopen -> today zero with yesterday retained; check while abroad/time-zone change and count caps.
4. First ever launch -> Home immediately. Deny location -> select manual Riyadh and calculate times. While Using -> travel / foreground change triggers city/prayer recompute. Always -> verify permission escalation; avoid claiming guaranteed background arrival.
5. Track prayer performed -> only a performed toggle, no inferred punctuality/jama'ah.
6. Download recitation lawfully; listen offline; delete file and show unavailable offline state; rights/source are recorded.
7. Validate exact all 10 notification titles/body strings, Arabic token inflection, no-history fallback, Iqama wording, and no duplicates on reschedule.
8. Distinguish verified Apple Developer active membership and team/signing from certificate possession.

Never falsify hardware/background results or license approvals. Report blocked assets explicitly.
