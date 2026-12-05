# Coaich

Coaich is a native, local-first workout companion for iPhone and Apple Watch. Preview the session before starting, log actual sets, and review what happened. An account or AI connection is not required.

For product priorities and design tradeoffs, see the [competitive review](docs/COMPETITIVE-REVIEW.md).

## Using the app

1. Open **Preview workout**. Review the default **Full-body starter** or your imported plan’s movement order, rep targets, rest, and suggested loads. Switch to **Quick workout** to choose a first movement without a plan. Start only when ready.
2. Log actual sets. Use the on-device coach’s setup and post-set cues; apply a suggested load only if it suits your warm-up. Suggestions come from your plan or comparable local sets, not guessed starting weights.
3. Open **Review workout** to see the whole plan and recorded results. Use **Form coaching** to prepare a scoped prompt and optionally share selected local footage with a coach of your choice. Paste feedback back to save it privately.
4. Finish the workout and review your history. Apple Health export, backup, import, and any sharing are explicit actions.

The optional camera and Watch counters are experimental; manual logging remains available. There is no direct ChatGPT sign-in or model call in the verified shared code. See the [product and architecture spec](docs/PRODUCT-ARCHITECTURE.md), [privacy boundaries](docs/PRIVACY.md), and [roadmap](docs/ROADMAP.md).

## Adaptive training

In **Preview workout**, set up a training profile with your goal, gear, experience, schedule, and time. Choose **Adaptive** to see a local plan before you start. After a set, you can optionally record how it felt. With enough comparable history, the next session explains why it repeats, eases, or adds a rep to the target. No model connection is required.

## Build on a Mac

Install Xcode and XcodeGen (`brew install xcodegen`), then run from the repository:

```sh
swift test
python3 -m unittest discover -s tools -p 'test_*.py'
xcodegen generate
open Coaich.xcodeproj
```

In Xcode, select your development team for both native targets, choose **Coaich** and your connected iPhone, then build and run. Use the paired Watch after the iPhone build succeeds. Grant camera, motion, and HealthKit permissions only as needed. Start with the synthetic plan and [device acceptance checklist](docs/DEVICE-TEST.md). Unsigned simulator CI does not verify physical installation, pairing, HealthKit behavior or sensor accuracy.

## Migrate DCC history

Make a consistent SQLite snapshot using DCC’s backup procedure; do not copy a live WAL database. On your Mac, run:

```sh
python3 tools/export_dcc.py /path/to/dcc-snapshot.db "$HOME/dcc-export.json"
```

Choose a destination outside any Git worktree. Transfer the export privately to Files on your iPhone. In Coaich, use **Import workout history or backup** and review the count before merging. Import preserves original session IDs, checked sets, normalized mass, original dose values, and cardio minutes. Original JSON is retained privately and omitted from the standard coach-results export. The importer does not read live SQLite files or rewrite DCC.

Use only synthetic data in this repo. Do not commit private workout data, recordings, exports, or credentials.
