# Coaich data boundary

Workout history, plans, calibration and recordings belong in the installed application, not this public repository. SwiftData contains a versioned local archive and disables CloudKit. The current set draft is stored in local app preferences. No analytics or cloud service is configured.

The DCC exporter reads a local snapshot in read-only mode, refuses existing destinations and writes owner-only files outside Git worktrees. DCC source records are retained locally in the archive; private backup exports include them, while coach results omit the original raw record. Both exports are user initiated and may contain sensitive training history. Do not send them without explicit consent.

Camera frames are processed on-device and not recorded by this implementation. WatchConnectivity transfers a set identifier, exercise and count, and experimental rep timestamps between paired devices; no raw video or motion streams. Workout mode requests HealthKit permission and discards the watch builder. Only the phone explicitly writes the final workout summary. Underlying health samples may be collected by the OS separately.

Never commit live databases, personal exports, camera recordings or motion traces. Use synthetic fixtures. Test migration, OS data protection, backup behavior, archive growth and recovery on hardware. The archive is a single transactional SwiftData record for this prototype, not a final scalable per-session schema. Local deletion does not erase Apple Health or files previously exported. Optional CloudKit, direct AI connectivity and private iCloud backup are future opt-in features.
