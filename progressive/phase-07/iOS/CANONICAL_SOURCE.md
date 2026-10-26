# Historical snapshot — not compiled

The three adapters in this folder (`WaqarAdhanSwiftAdapter.swift`, `WaqarLocalNotificationAdapter.swift`, `WaqarLocationDriver.swift`) were delivered with Phase 07. At Phase 02 they were byte-identical to the copies the app compiles. Since Phase 03 the compiled `WaqarLocationDriver.swift` differs: it has the `@preconcurrency` delegate conformance fix.

**Canonical, compiled location:** `progressive/phase-08/WaqarXcodeStarter/App/Services/`

- No Swift package or Xcode target references this folder. `Package.swift` here only builds `Sources/`, and `project.yml` only compiles `App/` and `Widgets/`. Nothing is compiled twice.
- Make changes in `App/Services/` only. This folder is kept unchanged as the Phase 07 delivery record (decided in Phase 02).
