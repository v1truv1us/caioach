# Coaich product and architecture

Coaich is a workout companion for iPhone and Apple Watch. It helps you understand a session before starting, log what you actually do, and decide what to focus on next. Manual workouts, locally prepared coaching guidance, and workout history work without an account or model API. Camera and Watch counts are optional estimates; your accepted count is the record.

## What a workout does

### Before you start

Open **Preview workout** before committing to a session. A loaded plan shows the full order, movement names, rep targets, rest periods, and any suggested loads with their source. With no imported plan, the preview opens on **Full-body starter** by default: two sets of eight Bodyweight squat, two sets of six Push-up, and two sets of eight Dumbbell row, in that order, with 60 seconds of rest after each set. It provides a reviewable example sequence, not a personal prescription, and does not specify weights. Switch to **Quick workout** to choose your first movement and add sets as you go without a prescribed order. An imported plan takes precedence over either choice. Starting is a separate action. Opening the preview does not mark a workout started.

The rep-based plan format is schema v1; set order is meaningful, including movement revisits. Each set specifies a catalog `exerciseID`, `reps`, and `restSeconds`, with optional `suggestedResistanceKg`. The optional number is in kilograms even when the UI displays pounds. Old plans without the optional field remain valid. A planned weight is a suggestion, not an actual load or an automatic increase. Plans are validated and previewed before being applied; unplanned logging can also capture time and distance.

Example of the format (illustrative only):

```json
{
  "schemaVersion": 1,
  "name": "Example session",
  "sets": [
    { "exerciseID": "goblet-squat", "reps": 8, "restSeconds": 60, "suggestedResistanceKg": 8 },
    { "exerciseID": "pushup", "reps": 6, "restSeconds": 45 }
  ]
}
```

### Adaptive plans and progression

The optional training profile stores goal, equipment category, experience, days per week, and available time in private local app preferences. Saving a profile unlocks the **Adaptive** choice without selecting it or starting a workout. The app picks from a small on-device set of templates, sizes the workout to the time choice, and uses the weekly schedule for a goal counter and template rotation. In-progress and imported plans are not silently rewritten.

When logging a rep-based set, the user can optionally record effort. The actual reps, actual load, optional effort, and optional planned target are distinct fields. The next adaptive plan considers only recent completed sessions for that exact movement. Two or more comparable sets at the same target and load, with the target met and all marked easy, can add one rep at the same load. A short or too-hard set can reduce the target and suppress reuse of the old weight. Missing or mixed evidence does not cause an increase. Goals bound the target range; the app never auto-increases weight.

The end-of-workout recap shows weekly workouts logged against the profile and an explainable next target for a matching movement when available. It does not measure body composition, diagnose injuries, or assert sensor accuracy.

### While you train

- The active screen shows your movement, current set, rep progress when a target exists, manual controls, recording options, and a separate **Review workout** view. The review preserves the whole plan order and distinguishes recorded, current, upcoming, and unrecorded sets. No plan means there is no invented upcoming order.
- For manual training, select a movement and log repetitions (with optional load and side), elapsed time, or distance as applicable. Save the actual result, including above-target reps. Recorded sets, current drafts, and rest state are saved locally. Finishing ends the session; **New workout** moves the finished session into history and starts with no active plan.
- **On-device coach** is deterministic. It explains the suggested number, gives a brief movement-specific setup reminder, and gives feedback when you save a set. The guidance uses the exact movement, the plan, and recent comparable local logs. It can repeat an applicable historical load after the rep target was met; it does not infer an increase, extrapolate a load from unrelated movements, guess a load when evidence is insufficient, or claim to judge form. The explicit plan load, if applicable, is shown as a plan suggestion. Review warm-up comfort and choose whether to apply a suggestion. The app does not overwrite a populated resistance input with a suggestion.
- If supported for this movement, you can enable experimental camera counting or send a set to the Watch. Accept or reject the Watch result before saving. Phone and Watch counts are never added. Agreement between event timestamps is diagnostic only, not automatic sensor fusion.

### Review, coaching, and history

**Form coaching** is a separate opt-in exchange, not the on-device coach. Choose the whole workout or a saved set. Preview a prompt containing that scope’s logged movements and values plus your question. Copy it to the current device, and paste into the coach you choose. Without visual evidence, the prompt asks for setup or recording advice only, not a form judgment.

You can pick a short video from Files. Coaich temporarily stages it and samples up to five stills locally. Review the images, choose which stills to share, and explicitly choose a destination. The original clip is a separate opt-in action, may contain audio/metadata, and only works with destinations that accept video. Still frames cannot establish motion or timing between frames. Paste a reply back to save a private note on the workout or set. Those notes can be reviewed, changed or removed; they are not part of the ordinary coach-results JSON. The app does not upload or analyze footage through a provider automatically.

Finished workouts are available in private history. There is an explicit Apple Health export action for completed workouts; it is not automatic. The app is not a medical product or a substitute for professional advice. Guidance does not diagnose pain, guarantee safety, or establish that a given lift was done correctly.

## Architecture decisions

| Boundary | Decision and tradeoff |
|---|---|
| Application | Native SwiftUI iOS 17+ app and paired watchOS 10+ app, plus shared Swift package. The dashboard, workout preview, active set, workout review and coaching views share the same workout state. XcodeGen creates the project from `project.yml`. |
| Domain rules | `Sources/WorkoutCore` owns movements, versioned plans, sessions, actual sets, archive validation, local training recommendations and coaching-prompt assembly. The package can be tested with synthetic fixtures independent of camera/watch hardware. UI files format and present recommendations, rather than inventing training data. |
| Local persistence | SwiftData stores one versioned JSON archive payload. Validation precedes writes; save errors roll back. The current-set draft uses local application preferences; the durable archive is authoritative. CloudKit is disabled. The single record simplifies early compatibility and transactional writes but needs scale and recovery tests before production. |
| Sensors | iPhone camera images are processed locally using native capture and pose detection. Watch motion is processed locally with calibration and haptics. WatchConnectivity transfers a set ID, movement, counted reps and optional event timestamps, not video or raw motion. The user controls which count is saved. No hardware accuracy claim is made. |
| Coaching | Local recommendation rules are offline and conservative. The current form-review workflow is provider-agnostic and manual: preview/copy, optional system share, paste response. A public repository does not imply user data is public. |
| Health integration | HealthKit permissions are optional. The iPhone explicitly exports a finished workout, uses stable sync metadata, and records the local receipt. Watch workout mode supports motion collection but discards its separate workout builder. Do not re-export something already recorded by another app. |
| Interchange | Plan JSON is inbound. Standard coach results omit archived raw DCC payloads and private pasted feedback. Private backup is a separate, broader export. Review and choose the destination; both outputs can contain sensitive training data. |
| DCC migration | A read-only tool converts a consistent local SQLite snapshot to an owner-only JSON export outside the Git worktree. Coaich imports normalized history with original IDs and doses, deduplicates completed sessions, retains original JSON privately, and does not write back to DCC. |
| Sign-in and cloud | Sign in with ChatGPT, a direct model API, and cloud sync are not part of the verified shared implementation. Any separate local integration must be reviewed and tested on its own branch; these docs do not assume it is merged. Authentication alone must not authorize workout, health or media sharing. |

## What is verified and what is not

- Swift/Python tests and native simulator builds are gates for the exact commit under review, not a guarantee of successful signing or installation on a user's devices.
- The CI smoke path uses synthetic data for preview, start, manual set save, relaunch persistence, workout review, and the form-coaching entry point. Screenshot artifacts are diagnostic, not a design or accessibility certification.
- Physical tests still need a signed iPhone install, a paired Apple Watch, explicit permissions as relevant, and representative tests of WatchConnectivity, camera and motion accuracy, HealthKit deduplication, longer local history/backup recovery and media staging. See [device acceptance](DEVICE-TEST.md).
- Independent watch-only durable workouts, automatic sensor fusion, hands-free set advancement, direct coach/provider connections, richer plan types and validated form analytics are not release claims. See [roadmap](ROADMAP.md) and [privacy boundaries](PRIVACY.md).

Do not commit live data, media, credentials or personal exports. Use the synthetic plan under `Examples/` for testing, not as training advice.
