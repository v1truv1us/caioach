# Gym Equipment Profiles and Imports

The Adaptive workout currently uses a broad equipment choice: bodyweight, dumbbells, or gym equipment. It does not import a gym's inventory or read a gym membership account.

## Integration options

- **VASA Fitness:** [Gym amenities](https://vasafitness.com/amenities/) and [strength machine categories](https://vasafitness.com/amenities/strength-machines/) can supply a checklist to confirm. VASA says [equipment and amenities can differ by club](https://vasafitness.com/join/). Its [member app documentation](https://vasafitnesssupport.zendesk.com/hc/en-us/articles/223692148-VASA-Fitness-App) does not document a public, machine-by-machine inventory API. Do not depend on private app endpoints or use member credentials to extract inventory.
- **Apple GymKit:** [Connects a workout to a compatible machine](https://support.apple.com/guide/iphone/use-gym-equipment-in-fitness-ajr140mppfx5/27/ios/27). That is a machine session integration, not a directory of every machine in a facility.
- **Equipment and club partners:** [EGYM publishes partner integrations](https://developer.egym.com/) for equipment, workouts, and member platforms. Evaluate only with a participating facility and a documented feed that actually provides facility-level availability. A machine vendor's workout sync is not evidence that it can enumerate a club's complete inventory.

## Recommended next increment

Create saved equipment profiles for Home and each gym. Use canonical equipment IDs (for example dumbbells, cable station, leg press, or rack), plus an optional weight increment or machine variation. Let the user pick the active profile without requiring background location. Prefill possible equipment from a published amenity or an explicit club export, but mark it unconfirmed. User confirmations and authorized inventory files are separate provenance; show when each was last checked and let the user override it. Only equipment confirmed available should constrain an adaptive plan. If a machine is missing or occupied, offer a reviewed substitute and preview the change.

Add a simple reviewable file import before building a paid or authenticated connector. A CSV or JSON preview should show which entries would be added, changed, or ignored and should never replace a saved profile without approval. Use facility IDs or an explicit user selection rather than guessing from a gym chain name. Avoid importing member data, barcodes, check-in history, or photos of people. The local planner must still work without an integration.

## First acceptance test

Use two fixtures for locations in the same gym chain, with different sets of machines. An advertised but unconfirmed machine must not appear in generated plans. A user edit or validated file import must affect only the selected gym's profile. Verify that switching profiles changes the next preview and never rewrites an active workout.
