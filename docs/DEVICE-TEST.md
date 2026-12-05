# First device acceptance checklist

After unsigned CI builds pass, generate the Xcode project and sign both targets. Run with a synthetic workout before importing real history.

- Permission denial: manual logging remains usable without camera, watch or HealthKit. Check launch and errors on both devices.
- Workout: begin, record repetitions, kg/lb, left/right/alternating, timed plank, distance; save, force quit and reopen. Confirm set drafts and rest timer, finish, start a new session, reopen history.
- Coach exchange: import a synthetic rep-based plan, reject invalid versions and unknown movements, preview and approve, log actual reps including above-target values. Export coach results and inspect the JSON.
- Backup: export outside Git; restore into an empty archive and merge into a nonempty archive twice. Confirm no duplicate IDs. Verify destructive confirmation and that local deletion does not delete Apple Health records or exported files.
- DCC: run read-only snapshot exporter, review counts and checked sets against DCC, verify original IDs and dose semantics. Keep the original snapshot. No live database changes.
- Camera: use a side-on portrait setup; compare manual and automatic counts for 3 sets per supported movement. Test partials, re-racking, other people, occlusion, interruption and camera denial. Treat counts as experimental.
- Watch: enable workout mode; confirm motion continues when wrist lowers. For curl counting, start motion, hold the extended position and capture it, then capture the flexed position; return to the extended position before counting. Repeat on both wrists. Test manual correction, phone request/result and duplicate/stale request rejection. End workout mode and confirm it does not create a separate HealthKit workout. Test disconnect and reconnection; a pending request is not durable across phone restart.
- Hybrid: camera and watch may run together; review counts and experimental event agreement, never add them. Check device clock differences and detection latency before implementing automatic fusion.
- Apple Health: finish a new workout and explicitly export once; check correct activity type and duration, then reopen Coaich and confirm receipt. Verify repeated save behavior and check Apple Health for duplicates. Do not export already logged workouts.
- Release gate: measure precision, recall, exact set accuracy and latency per movement and device. Record only consented diagnostic data outside Git. A successful compile is not evidence of accurate rep counting.

## First smoke test
Use `Examples/synthetic-plan.json` (synthetic, not a personal prescription). Import and approve it before beginning the workout. Verify the app advances through three sets, preserves the actual counts and rest duration, and exports the results. Use manual counting or simulate the motions without resistance as needed. Do not treat this as an exercise recommendation.


## Workout review and form-coaching handoff

- In an active synthetic plan, open **Review workout**. Confirm completed, current and upcoming sets remain in plan order and that returning to the active screen keeps the draft.
- Open **Form coaching** or **Coach set**. Preview and copy the prompt; verify only the selected workout or set is included. No media or model call is required to save a synthetic text reply.
- If testing media on-device, use a non-personal sample MOV or MP4 under 90 seconds. Choose it from Files, deselect some sampled stills, and confirm sharing offers only the chosen stills. You can choose Save to Files for the test without sending anything to a provider. Removing prepared media must not delete the source clip.
- Paste a synthetic reply back into Coaich. Save, relaunch, and reopen the same workout/set to verify it persists but does not appear under a different set. Verify the standard coach results omit the note and private backup contains it. Real provider upload and feedback quality require a separate opt-in test.
