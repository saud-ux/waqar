# WAQAR — Approved Prayer Widget Implementation Prompt
Status: APPROVED 2026-11-06.
Project: saud-ux/waqar (native Arabic-first RTL SwiftUI / WidgetKit app).

## Mission
Implement the APPROVED ivory/forest-green prayer widget design for WAQAR, using the attached vector references in ./references and the owner's original PNG comparison images when available (downloadable companion bundle in the conversation). Do NOT redesign the Home, Quran, Adhkar, or Qibla pages. Keep all existing widget identifiers and App Group functionality. Start by studying the live repository source, not by creating a duplicate widget project.

## Must inspect in code
- progressive/phase-08/WaqarXcodeStarter/Widgets/WaqarWidgets.swift
- progressive/phase-08/WaqarXcodeStarter/Widgets/WaqarWidgetViews.swift
- progressive/phase-08/WaqarXcodeStarter/Widgets/WaqarDailyWidgetViews.swift
- progressive/phase-08/WaqarXcodeStarter/App/Screens/HomeScreen.swift
- progressive/phase-08/WaqarXcodeStarter/App/WaqarApp.swift
- progressive/phase-08/WaqarPresentationCore/Sources/WaqarPresentationCore/WaqarPresentationModels.swift
- Resolve and inspect actual prayer state, local store, deep-link router, WidgetKit providers and tests imported by these files.

## Visual direction LOCKED
- Primary widget: premium quiet ivory cream #F8F6EF, dark forest ink #294936, muted text #536D58, soft sage pill #E6EBDD.
- Alternative dark widget: #294936 background, ivory #F8F6EF ink, soft sage accents.
- Greatly rounded corners, faint architectural arch detail, subtle bell symbol, generous whitespace; calm, high-contrast, readable, Arabic RTL. No blue, loud gradients or white-on-ivory clock text.
- Rebuild all visuals in native SwiftUI shapes/text/SF symbols, NOT as a screenshot. Preserve approved WAQAR icon and existing brand.
- Match references/05-states-light.svg and 06-states-dark.svg. Illustrative times in references MUST NOT be hardcoded. Design mockups are styling only; exact logic below wins if a generated mockup depicts conflicting post-confirmation content.

## ONE shared state machine, used in Home and relevant prayer widgets
A) BEFORE ADHAN — heading exactly «الصلاة القادمة». Large actual prayer name e.g. «الظهر», real local clock time, «متبقي على الأذان» and clear live system-rendered countdown; optional city and tasteful circular progress ring. No X button before adhan.

B) ENTERED & UNCONFIRMED (first 30 minutes after actual adhan, consistent with HomeScreen.enteredWindow) — heading exactly «دخل وقت الصلاة». Show current prayer (e.g. «الظهر»), elapsed since adhan e.g. «منذ ٥ دقائق», footer «التالية: العصر ٣:٠٨ م» from actual schedule. Include a large tappable sage pill «صليتها؟» with a visible × icon. The X means only *not confirmed in WAQAR*, never claim user missed prayer. No automatic assumption about worship.

C) CONFIRMED by user touching «صليتها؟» — write performed state for the precise local day + prayer identifier using existing local state store, idempotently. Show ✓ acknowledgement when next rendered; stable widget must immediately switch into upcoming-next-prayer presentation (e.g. العصر with countdown); do not keep asking «صليتها؟» for the performed prayer. Provide undo inside app. App + widget both reflect confirmation through shared state. Updates subject to WidgetKit processing, do NOT promise an instantaneous animation.

After 30-minute entered window, show true next prayer even if prior prayer remains unconfirmed; never auto-mark it performed. Midnight / travel / time-zone / city changes must be correct. Future prayer time is not a pretext for falsely asserting current prayer was prayed.

## Widget interaction
- On supported OS, use real WidgetKit Button(intent: AppIntent) for «صليتها؟», persisting through existing shared App Group/local state mechanisms BEFORE returning from perform(). Interaction must not be a fake button that only opens Home. When unsupported, provide an honest in-app confirmation fallback.
- Use system-driven Text(date, style: .timer) / appropriate supported controls for countdown; timeline boundaries at adhan, 30-min cutoff, local day change. WidgetKit refreshes are not guaranteed every minute.
- Preserve all existing WidgetKind raw identifiers so existing placed widgets survive updates.
- For small widgets, use one widgetURL fallback. For medium widgets, use SwiftUI Link controls for independent destinations where required.
- Keep readable in .widgetRenderingMode fullColor, accented/tinted/clear, light/dark, Dynamic Type, VoiceOver. Tapping buttons should be comfortable on small widget.

## Additional AGREED widget destination corrections (no screen redesign)
- «آية اليوم» must open the SAME displayed verse in Quran reader, not generic Home.
- «دعاء اليوم» must open the SAME verified released dua in content view, not generic Home. Do not invent, publish or distribute unreviewed religious text.
- «التقويم الهجري» must open calendar screen, not Home.
- «ورد اليوم» medium widget has distinct clickable zones: Quran section -> resume Quran; Adhkar section -> Adhkar. On medium use separate Link controls. Existing generic widgetURL fallback may remain for unused space.
- Leave unrelated routes unchanged, and display truthful unavailable states when source data is absent.

## Tests & acceptance
1. Before adhan: upcoming prayer/clock/countdown, no «صليتها؟».
2. At and five minutes after adhan: entered heading, elapsed, visible × «صليتها؟», computed next prayer.
3. One tap: persisted prayer performed, ✓ acknowledgement, stable new upcoming-prayer state. Duplicate taps idempotent; in-app undo works.
4. 30+ minutes after adhan without tap: next prayer displayed, previous prayer remains not confirmed.
5. Local midnight, time-zone change, city change, stale snapshot, no permissions and offline conditions: no invented schedule.
6. VoiceOver and Arabic RTL text accurate, no tiny or clipped times; no white clock text on ivory; test dark and tinted/clear.
7. Home and widget share the same calculation and do not contradict one another.
8. Destination tests for verse, dua, calendar and two areas of medium Wird widget.
9. Produce actual Xcode previews / iPhone Simulator or device captures of 3 states in both themes, with assertions. Run CI tests; report verified runs and explicit pending checks.

## Deliverables when implementing
- Focused SwiftUI/widget/shared-state/deep-link/AppIntent patches and tests.
- File-level summary and verified CI / screenshot evidence.
- No code changes to unrelated screens and no App Store release or production publishing without approval.

## Official Apple docs
- https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities
- https://developer.apple.com/documentation/widgetkit/creating-a-widget-extension
- https://developer.apple.com/documentation/widgetkit/optimizing-your-widget-for-accented-rendering-mode-and-liquid-glass
