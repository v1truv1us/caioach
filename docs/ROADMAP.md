# Roadmap and implementation status

Tracked in dependency order. “Implemented” means the shared code contains the behavior; see exact-commit CI and [device acceptance](DEVICE-TEST.md) for verification. Do not treat simulator results as device or release acceptance.

| Area | Current boundary | Next work |
|---|---|---|
| Native app and workout UX | iPhone and Watch targets; dashboard, before-start preview, active logging, whole-workout review, and private history. | Physical signing, device/screen-size accessibility, and realistic recovery tests. |
| Workout core and plans | Reps, timed and distance logging; rep-based JSON plan and optional suggested kg. Before-start review and conservative local coaching. | Richer timing/distance plans, workout authoring, fatigue context, more sophisticated progression, and deliberate circuit/superset behavior. |
| Migration and store | Private DCC snapshot export/import, versioned local archive, deduplicating merge, and full restore into an empty archive. | Representative historical migration, growth, data protection, and crash-recovery tests. |
| Camera | Experimental posture and repetition profiles with manual fallback. | Per-movement accuracy on diverse hardware, positions, and lighting; improve movement coverage, camera placement, and equipment cases. |
| Watch and agreement | Paired set handoff, active motion, haptics, calibration/curl counting, manual correction, and experimental timestamp comparison. | Pairing and reconnect tests; no automatic fusion and no watch-only durable sessions yet. |
| Form coaching and exchange | Prepare and copy a scope-limited prompt, optionally share selected clip or stills, and save pasted feedback as a private note. | Explicitly approved provider integration, sign-in, client media constraints and consent, response quality evaluation, and richer plan exchange. No verified direct provider path in shared code. |
| Apple Health | User-initiated iPhone export plus receipt; Watch maintains workout mode but does not save a second workout. | Real-device authorization, actual Apple Health duplicate checks, and correct activity details. |
| Distribution | Prototype/device-test scope. | Device acceptance and release validation; no production release or automatic cloud sync. |

## Adaptive coaching scope

The first offline loop supports an optional profile, template-based sessions, optional per-set effort, conservative rep progression from recent matching sessions, and a weekly completion recap. More equipment-specific substitutions, editing a planned sequence without reimporting it, multi-week programming and lift trend views, and the user-approved model connection remain future work.

See [gym equipment profiles and imports](GYM-EQUIPMENT.md) for verified integration limitations and the next equipment increment.

## Release gates

Measure precision and recall by movement and tracking mode against labeled recordings (initial targets 95% each), exact-set accuracy (90%) and latency (500 ms after completion). These are engineering targets, not verified metrics. Confirm manual fallbacks, no double counting, no silent data loss, and no duplicate HealthKit sessions in replay and device tests. Do not present unvalidated pose estimates as exercise-safety or medical evidence.
