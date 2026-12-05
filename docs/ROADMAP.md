# Roadmap and implementation status

- M0: shared Swift package, native iOS/watchOS targets, CI — implemented; reverify latest build.
- M1: local workout execution, 37-movement catalog, reps/time/distance, private archive/draft/recovery — initial implementation.
- M2: private DCC snapshot exporter and SessionV2 importer; backup, merge, restore — initial implementation; validate real history on device.
- M3: Vision capture and movement profiles — experimental; synthetic regression tests written.
- M4: movement coverage — manual fallback; additional automatic detectors, machine/cable specifics, camera angle calibration and barbell tracking remain.
- M5: watch companion, set handoff, correction, haptics and explicit workout mode — initial implementation; paired hardware needed.
- M6: Core Motion curl detector — experimental; exercise-specific calibration, watch-only durable sessions remain.
- M7: one-to-one event agreement and manual authoritative count — initial implementation; automatic sensor fusion, synchronized clocks and live event handoff remain.
- M8: rest timer and set completion — manual confirmation; automatic set transitions, supersets/circuit-specific execution and hands-free cues remain.
- M9: rep-based versioned coach plan import/approval/execution, results export — initial implementation; timed/distance plans and direct integrations remain.
- M10: user-initiated HealthKit export and history — initial implementation; duplicate verification and advanced analytics remain.
- M11: physical device testing and release — pending.

## Release gates
Measure precision and recall per movement and tracking mode against labeled recordings (target 95% each), exact-set accuracy (target 90%), and latency (target 500ms after completion). No silent data loss, double counting or duplicate HealthKit sessions in replay/device tests. Manual fallback always available. No medical or injury-prevention claims based on unvalidated pose estimates.

## Limitations
This is a first device-test candidate, not a finished production release. The private SwiftData archive is one record; growth and migration require testing. CloudKit, live AI integration, exercise demonstrations, video clips, form feedback, complete DCC detector migration, and advanced analytics are deferred. No personal data belongs in Git.
