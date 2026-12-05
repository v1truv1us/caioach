# Coaich data boundary

Workout history, plans, calibration and recordings belong in the installed application, not this public repository. SwiftData contains a versioned local archive and disables CloudKit. The current set draft and optional training profile are stored in local app preferences. Optional effort and the plan's rep target are kept with the logged set. Removing the profile does not remove saved workouts. The training profile is not part of a workout archive export. No analytics or cloud service is configured.

The DCC exporter reads a local snapshot in read-only mode, refuses existing destinations and writes owner-only files outside Git worktrees. DCC source records are retained locally in the archive; private backup exports include them, while coach results omit the original raw record. Both exports are user initiated and may contain sensitive training history. Do not send them without explicit consent.

Camera frames are processed on-device and not recorded by this implementation. WatchConnectivity transfers a set identifier, exercise and count, and experimental rep timestamps between paired devices; no raw video or motion streams. Workout mode requests HealthKit permission and discards the watch builder. Only the phone explicitly writes the final workout summary. Underlying health samples may be collected by the OS separately.

Never commit live databases, personal exports, camera recordings or motion traces. Use synthetic fixtures. Test migration, OS data protection, backup behavior, archive growth and recovery on hardware. The archive is a single transactional SwiftData record for this prototype, not a final scalable per-session schema. Local deletion does not erase Apple Health or files previously exported. Optional CloudKit, direct AI connectivity and private iCloud backup are future opt-in features.


## Optional form coaching

Coaich builds a previewable coaching prompt from the selected workout or saved set. It does not send the prompt, open an account, or call a model API. The iPhone-only clipboard copy expires after ten minutes and is not shared through Universal Clipboard. You paste it into the coach you choose.

If you choose a video from Files, Coaich makes a protected temporary copy and samples up to five still images locally. You can choose which stills to share, or explicitly share the original clip. The original may include audio and metadata; JPEG stills made from decoded frames do not carry the clip’s audio or original file metadata. Review what is visible, including bystanders, before sharing. Prepared files can be removed from the form; stale staging folders are pruned on a later preparation and iOS can purge temporary files.

Paste coach feedback back into Coaich only if you want to keep it with the workout or set. Saved feedback is included in a private backup, not in the standard coach-results export. Deleting a local workout deletes its local feedback, not copies already shared. No media is added to workout history or backups.
