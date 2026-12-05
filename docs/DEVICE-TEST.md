# First device acceptance checklist

After unsigned CI builds pass, generate the Xcode project and sign both targets on a Mac. Test on an iPhone and paired Apple Watch.

- Start a manual session, save multiple sets with resistance, force quit, reopen and verify all saved sets.
- Finish, start a new session, reopen and confirm the old session remains in history.
- Import a synthetic plan, preview it, approve it, record a set, confirm the next prescribed movement and rest interval; reject malformed and unknown-version plans.
- Export a synthetic archive and inspect its contents locally.
- Camera: test permission denial, side-on framing, orientation, occlusion, setup and rerack motions, cancellation and stale callbacks. Compare counts to ground truth for three sets each of squats and push-ups. Record only synthetic or explicitly consented diagnostic data outside git.
- Watch: test manual correction and experimental curl detector; compare against ground truth with both wrists, different orientations and tempos. Watch-to-phone synchronization and HealthKit are not implemented yet.
- Do not assume reliable rep counts from a successful compile. Mark failures per movement and tracking mode.
