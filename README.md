# CAIoach

A native, local-first workout companion for iPhone and Apple Watch. Camera and wearable repetition detection, reliable workout execution, and coach-neutral workout exchange.

## Development
The initial Swift package is intended to contain platform-independent workout and tracking logic. Native sensor adapters and application targets will follow. No cloud service or AI subscription is required for workout execution.

## Principles
User-confirmed repetitions are authoritative. Automatic detection must have manual fallback. Camera and watch observations must not double-count repetitions. HealthKit summaries are not a substitute for detailed training records. Process sensor data on-device by default; never commit personal training records or raw recordings.

See `docs/ROADMAP.md` for planned implementation and verification gates.
