# PulseCore

An iPhone and Apple Watch app that explains your body in plain words, using what Apple Health already has.
Everything is worked out on the phone. There is no account, no server and no tracking.

PulseCore is not a medical device. Recovery, energy and stress are its own estimates.

## Open it

1. Open `PulseCore.xcodeproj` in Xcode 27.
2. Choose the **PulseCore** scheme and an iPhone simulator, then Run.
3. Tap **See an example first** to look around with a made-up person.

To run it on your own iPhone, pick your team under *Signing & Capabilities* for each target and change the bundle ids and the app group
(`group.app.pulsecore`, also in `Shared/Glance.swift`) to your own. The app needs iOS 26 and watchOS 26 or newer.

## What is where

| Folder | What it holds |
|---|---|
| `Packages/PulseEngine` | Every calculation and every sentence about a result. No UI, no HealthKit, tested on its own |
| `PulseCore` | The iPhone app: `Screens`, `Design` (colors, cards, charts), `Health` (reading Apple Health, live workouts), `App` |
| `PulseCoreWidgets` | Home Screen and Lock Screen widgets, and the workout on the Lock Screen |
| `PulseCoreWatch`, `PulseCoreWatchWidgets` | The watch app and its complications |
| `Shared` | Colors and the small snapshot that widgets and the watch show |
| `PulseCoreUITests` | Walks every flow the way a person would |

[PLAN.md](PLAN.md) has the journeys, the screens and how each result is worked out, with sources.
[Docs/healthkit.md](Docs/healthkit.md) lists everything read from Apple Health.

## Tests

```sh
swift test --package-path Packages/PulseEngine
xcodebuild test -project PulseCore.xcodeproj -scheme PulseCore -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

No outside packages are used. All data in the example and in the tests is made up.

## Not tried yet

Everything above ran in the iPhone and Apple Watch simulators, with Health data written in for the test. It has not run on a real
iPhone or Apple Watch, so live heart rate, Face ID, notifications, the camera and Apple's on-device model still need a real device.
