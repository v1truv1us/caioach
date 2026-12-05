# Coaich

Native, local-first workout companion for iPhone and Apple Watch.

## Build on a Mac
Install Xcode and XcodeGen (brew install xcodegen). From this repository:
```sh
swift test
python3 -m unittest discover -s tools -p 'test_*.py'
xcodegen generate
open Coaich.xcodeproj
```
Choose your development team for both targets, enable HealthKit for both if Xcode requests it, and run the Coaich scheme on your connected iPhone. Install the paired watch app. Allow camera, motion and HealthKit permissions only as needed. See [device acceptance](docs/DEVICE-TEST.md). CI compiles unsigned simulator builds; physical sensor and signing tests are separate.

## First device-test candidate
- Private SwiftData workout archive, current-set draft recovery, completed history, explicit start/finish, rest timers, manual repetition, time and distance logs, pounds/kg and side selection.
- Experimental Vision camera counters for squat/lunge, push-up, curl and hinge families; manual fallback. Thresholds, camera orientation, setup rejection and movement accuracy still require real hardware calibration.
- Experimental watch curl counting, haptics, explicit workout mode, and manual correction. Phone sends the active set; watch queues a count for user review. Experimental timestamp agreement never adds counts together. No automatic fusion or full watch-only logging yet.
- Coach JSON plan import/approval/execution and separate training-results export. Plan schema v1 is rep-based; no automatic external AI access.
- User-initiated iPhone HealthKit export with stable sync metadata and local receipt. Watch workout builder is discarded, not saved. Do not export a workout already recorded in another app.
- Private backup export, full restore into an empty archive, non-overwriting completed-session merge, and confirmed deletion. No automatic cloud sync.

## Migrate DCC history
Make a consistent SQLite snapshot using DCC's existing backup procedure; do not copy a live WAL database. On your computer, run:
```sh
python3 tools/export_dcc.py /path/to/dcc-snapshot.db "$HOME/dcc-export.json"
```
Choose a destination outside any Git worktree. Transfer the export privately to Files on the iPhone, then use Import workout history or backup in Coaich and review the count before merging. Original DCC session IDs, checked sets, load in kg, original dose values and cardio minutes are imported; the full source JSON is kept privately in the backup. Original legacy payloads are omitted from coach results. The app does not import live SQLite files, and does not rewrite DCC. The exporter is tested using synthetic data only.

See [privacy](docs/PRIVACY.md) and [roadmap](docs/ROADMAP.md) for boundaries. Do not commit personal records. No production release or hardware accuracy claim.
