# Competitive Review and Product Direction

Reviewed December 5, 2026 using official product descriptions. These comparisons describe advertised capabilities, not an independent accuracy or outcome test.

## Decision

Keep the native iPhone and Watch architecture and the local source of truth. Change what we prioritize: build the loop that changes next week's training from this week's results before expanding rep detection, adding a general chatbot, or chasing live form feedback across movements. Sign-in is an optional way to reach a coach, not a requirement to plan or finish a workout.

## What the market already covers

| Product | What it does | Implication for CoAIch |
| --- | --- | --- |
| [Fitbod workout generation](https://help.fitbod.me/hc/en-us/articles/360004429814-How-Fitbod-Creates-Your-Workout) and [load guidance](https://help.fitbod.me/hc/en-us/articles/43489869175063-How-does-Fitbod-decide-my-sets-reps-and-weight) | Builds sessions from goals, equipment, time and prior sets; adjusts future loads and reps, with optional reps-in-reserve input. | Preview is necessary but not enough. Record how hard the work felt and close the loop on the next session. |
| [SHRED](https://apps.apple.com/us/app/shred-fitness-gym-workouts/id1439828095) | Personalized programming, demos and voice cues, progress tracking, and a separate AI coach chat. | A few focused cues inside the workout are worth more to the initial product than a generic chat tab. |
| [Motra, formerly Train Fitness](https://apps.apple.com/us/app/motra-ai-workout-fitness-coach/id1548577496) | Automatic exercise recognition and rep tracking using Apple Watch motion. | Watch counting is useful but not distinctive by itself. Keep confirmation and correction easy; never blend two observers into an unreviewable count. |
| [Tempo](https://apps.apple.com/us/app/tempo-home-workout-fitness/id1501671678) and [Peloton IQ](https://www.onepeloton.com/peloton-iq) | Tempo advertises iPhone-camera form guidance and effort-based next-set recommendations. Peloton advertises live form feedback, rep tracking and suggested weights using compatible equipment cameras. | Treat live form feedback as a separate, testable capability. Sensor placement and exercise coverage matter; the availability of a model does not solve those problems. |

## Product direction and remaining work

1. **A plan that fits the user.** Capture one primary goal, equipment, training days, time per session, and experience. Start with a small reviewed template library. Show exercise order, sets, rep targets, rest, and suggested load with its source. Allow exercise substitution and target adjustments before Start; keep Quick workout as an explicit alternative. When no trustworthy load is available, ask for a starting load or leave it open rather than inventing one.
2. **Feedback that changes the next workout.** Record actual reps and load, plus an optional low-friction effort check. Track warm-up versus working sets, overrides and skipped movements so completion alone is not confused with readiness. Start with a deterministic, explainable repeat / reduce / progress decision for the next matching session. Respect available equipment increments; don't progress automatically on one set, unreliable counts, uncertain effort or an interrupted training history. Show the proposed change and let the user accept or edit it.
3. **Progress the user can see.** Show weekly plan adherence and one relevant trend for a selected lift or goal. After finishing, explain one recommendation for the next session and cite the logged sets or effort that led to it. Scope the initial coach to strength training and consistency; don't imply that load trends alone measure general fitness or body composition.
4. **Add model-assisted review without putting the workout online.** Preserve the existing explicit clip / still sharing, and validate one real iPhone round trip first. A future provider integration can explain recommendations or propose structured edits, but the app validates every proposal against known exercises, supported units and plan limits. Nothing is applied or uploaded automatically. Signing in does not grant permission to send training history or footage and does not prove access to a model API.
5. **Prove one live technique cue before broadening it.** Start with one movement and specified camera views, ground feedback in observations rather than injury claims, abstain when the angle or signal is poor, and compare against consented labeled examples. Keep manual logging and offline rest timers available regardless of camera, Watch or provider state.

## First acceptance gate

A user can start without an account, preview a plan that fits their equipment, change a target, finish a workout while offline, enter effort if they wish, and see a concrete and editable suggestion for the next session based on saved facts. A deliberately low-confidence sensor reading does not change the plan. Camera or coach features remain opt-in and clearly identify what was and was not observed.

The first increment now implements a goal/equipment profile, conservative offline template selection, optional effort, next-session repeat / ease / small rep progression, and a weekly completion recap. It retains starter and imported plans, preview, guidance, and explicit form-review sharing. Editable substitutions, broader lift trends and multi-week programming, model integration, and evaluated live form feedback remain future work. This review supports extending the existing architecture, not replacing it.ns, workout preview, local historical load suggestions, in-session cues, and an explicit form-review handoff. It does not yet implement goal-based program generation, multi-session progression based on effort, or an in-app model-backed coach. This review recommends extending the existing architecture, not replacing it.
