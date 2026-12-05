# Coaich data boundary

Workout history, personal plans, calibration and recordings belong to the installed application, not this public repository. The initial SwiftData store contains a versioned archive payload and explicitly disables CloudKit. No analytics or external service is configured. Export is user initiated; exported files can contain personal information and should be handled accordingly.

Never commit live databases, personal exports, camera recordings or motion traces. Use synthetic fixtures. Future cloud backup, diagnostics and coach access must be separate opt-in features. No raw camera frames should leave the device by default.

The current archive is saved transactionally as one record. This is a prototype storage design, not a final scalable per-session schema. Test migration, data protection, backup behavior, archive growth and recovery on physical hardware before release. Do not silently replace an unreadable database.
