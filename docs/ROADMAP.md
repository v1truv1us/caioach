# Roadmap
- M0: shared Swift package, tests, native iOS/watchOS targets.
- M1: exercise catalog, offline runner, manual logging, rest timers, durable checkpoints.
- M2: private legacy workout import with stable IDs and unit preservation; never commit personal data.
- M3: Vision camera tracking and labeled regression fixtures.
- M4: audit movement coverage, unilateral and alternating reps, setup/rerack rejection, cable and machine movements.
- M5: watch companion, mirrored sessions, haptics, manual corrections.
- M6: Core Motion detectors, watch-only sessions.
- M7: timestamp reconciliation and sensor fusion; one canonical rep stream.
- M8: hands-free set transitions with confirmation and interruption recovery.
- M9: versioned coaching prescription/result exchange, explicit import approval.
- M10: HealthKit single-writer synchronization and history analytics.
- M11: device verification and release.

## Release gates
Measure precision and recall per movement and tracking mode against labeled recordings (target 95% each), exact-set accuracy (target 90%), and latency (target 500ms after completion). No silent data loss, double counting or duplicate HealthKit sessions in replay tests. Manual fallback always available. No medical or injury-prevention claims based on unvalidated pose estimates.

## Current limitations
The initial package accepts normalized rep candidates only. It does not capture video, access motion sensors, implement fusion, persist sessions or provide a native app UI. Confidence and timing thresholds are provisional and must be calibrated per exercise.
