# First device acceptance checklist

After unsigned CI builds pass, generate the Xcode project and sign both targets. Run with a synthetic workout before importing real history.

- Permission denial: manual logging remains usable without camera, watch or HealthKit. Check launch and errors on both devices.
- Workout: from the dashboard, open **Preview workout**, switch to **Quick workout**, check the first movement, cancel and ensure no workout began, then reopen and explicitly start. Record repetitions, kg/lb, left/right/alternating, timed plank, distance; save, force quit and reopen. Confirm set drafts and rest timer, finish, start a new session, reopen history.
- Plan preview: import and apply the synthetic rep-based plan. Confirm order, target reps and rest before starting; try a local copy with optional `suggestedResistanceKg` and one without. Old plans still load. Check the default **Full-body starter** separately: 2×8 Bodyweight squat, 2×6 Push-up, 2×8 Dumbbell row, with 60-second rests and no plan-specified weights; try a quick workout and confirm it is labeled unplanned. Reject invalid schemas, unknown movements, and invalid prescribed weights.
- Backup: export outside Git; restore into an empty archive and merge into a nonempty archive twice. Confirm no duplicate IDs. Verify destructive confirmation and that local deletion does not delete Apple Health records or exported files.
- DCC: run read-only snapshot exporter, review counts and checked sets against DCC, verify original IDs and dose semantics. Keep the original snapshot. No live database changes.
- Camera: use a side-on portrait setup; compare manual and automatic counts for 3 sets per supported movement. Test partials, re-racking, other people, occlusion, interruption and camera denial. Treat counts as experimental.
- Watch: enable workout mode; confirm motion continues when wrist lowers. For curl counting, start motion, hold the extended position and capture it, then capture the flexed position; return to the extended position before counting. Repeat on both wrists. Test manual correction, phone request/result and duplicate/stale request rejection. End workout mode and confirm it does not create a separate HealthKit workout. Test disconnect and reconnection; a pending request is not durable across phone restart.
- Hybrid: camera and watch may run together; review counts and experimental event agreement, never add them. Check device clock differences and detection latency before implementing automatic fusion.
- Apple Health: finish a new workout and explicitly export once; check correct activity type and duration, then reopen Coaich and confirm receipt. Verify repeated save behavior and check Apple Health for duplicates. Do not export already logged workouts.
- Release gate: measure precision, recall, exact set accuracy and latency per movement and device. Record only consented diagnostic data outside Git. A successful compile is not evidence of accurate rep counting.

## Adaptive coaching loop

- In **Preview workout**, save a training profile. Confirm the current choice stays on the starter until selecting **Adaptive**. Compare bodyweight and dumbbell profiles and short/long sessions, and verify the weekly goal is explicit. The editor changes a future preview, not an active session or an imported plan.
- Save two comparable planned sets with the same weight and **Had plenty left**. Finish and verify the next matching recommendation can add one rep without raising the weight. Repeat with **Too hard**, missing effort, and mismatched weights; confirm the app eases or holds rather than increasing.
- Verify effort and planned targets survive relaunch, older backups still open, no account or connection is needed, and removing the local profile leaves recorded workouts intact.

## On-device coaching and first smoke test
Use `Examples/synthetic-plan.json` (synthetic, not a personal prescription). Import and approve it before beginning the workout. Verify the preview lists all three sets and only the explicit **Start workout** action opens the active set. Save actual reps below and above target, confirm feedback changes, and verify the stated rest and active set progress. Check that preview and active screen convert matching suggested weights consistently when switching pounds/kg, that blank history does not produce a fabricated weight, and that **Use suggestion** never overwrites a populated entry. Export coach results and inspect the JSON. Use manual counting or simulate the motions without resistance as needed. Do not treat this as an exercise recommendation.

## Workout review and form-coaching handoff

- In an active synthetic plan, open **Review workout**. Confirm completed, current and upcoming sets remain in plan order and that returning to the active screen keeps the draft.
- Open **Form coaching** or **Coach set**. Preview and copy the prompt; verify only the selected workout or set is included. No media or model call is required to save a synthetic text reply.
- If testing media on-device, use a non-personal sample MOV or MP4 under 90 seconds. Choose it from Files, deselect some sampled stills, and confirm sharing offers only the chosen stills. You can choose Save to Files for the test without sending anything to a provider. Removing prepared media must not delete the source clip.
- Paste a synthetic reply back into Coaich. Save, relaunch, and reopen the same workout/set to verify it persists but does not appear under a different set. Verify the standard coach results omit the note and private backup contains it. Real provider upload and feedback quality require a separate opt-in test.
