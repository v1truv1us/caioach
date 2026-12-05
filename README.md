# Coaich

Native local-first workout companion for iPhone and Apple Watch.

## Build on a Mac
Install Xcode and XcodeGen (brew install xcodegen), then:
```sh
swift test
xcodegen generate
open Coaich.xcodeproj
```
Choose your development team for both targets in Signing & Capabilities. Select a connected iPhone and run the Coaich scheme. Install the companion on a paired watch. Allow camera and motion access as requested.

## Prototype
iPhone: manual sets, optional resistance in kg, current session persistence, rest timer, JSON result export, validated coach plan preview, experimental side-view squat and push-up camera counter.
Watch: experimental wrist-orientation curl counter and manual correction. Standalone prototype only; no synchronized session or HealthKit workout session yet.

## Device validation
Compare camera and watch counts against manual counts; test setup movements, occlusion, interruptions, orientation, low light and permissions. No accuracy claims. Do not use automatic form estimates for injury prevention. Current storage retains only the current session; export before starting a new one. No personal data belongs in this public repository.

See docs/ROADMAP.md for planned work. DCC remains unchanged. 
