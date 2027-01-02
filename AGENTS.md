# AGENTS.md

For a coding agent, and for whoever continues PulseCore on a Mac. Read this first, then [PLAN.md](PLAN.md) (journeys, screens, how every
result is worked out) and [Docs/healthkit.md](Docs/healthkit.md) (everything read from Apple Health).

PulseCore is an iPhone and Apple Watch health app. It reads Apple Health and explains sleep, heart, energy and training in plain words.
Everything stays on the phone: no account, no server, no tracking, no outside packages.

## 1. Status

Last updated January 2, 2027. Keep this section true: change it in the same commit as the work.

### How far each part is proven

- **Written** means the code is in the repo.
- **Built** means a Mac compiled it. The last commit known to compile is `d5cd3d0`: iPhone app, watch app, widgets and UI tests, Xcode 26.6.
  **Everything after it has never been compiled.** Those edits are small (about 250 lines) and have no syntax errors, but types are unchecked. List them with
  `git diff d5cd3d0 -- '*.swift'`.
- **Seen** means it ran in a simulator and was looked at or walked by a UI test.
- Nothing has ever run on a real iPhone or Apple Watch.

| Part | Written | Built | Seen |
|---|---|---|---|
| Calculations and sentences (`PulseEngine`) | yes | yes, newest code, on Linux with Swift 6.1 | 50 of 50 tests pass on the newest code |
| First version of all screens, widgets, watch app | yes | yes | all screens in light, dark and large text; 15 of 16 UI walks passed at least once. Much has changed since |
| Sharing only steps from Apple Health | yes | yes | not proven: the walk stops at Apple's own permission sheet (`testHealthPartly`) |
| Clearer first open and setup, for four kinds of new user | yes | yes | never |
| Shorter Today, Body and Recovery pages | yes | yes | pictures in light mode on iOS 26, then small fixes that are not built |
| Training, Journal, Lab results, Look back, workout page in their new, shorter form | yes | yes | never |
| One-time hint on each tab | yes | yes | Today and Body only |
| A workout that was cut off is saved up to that moment (iPhone) | yes | yes, later edits not | the walk passed once (`testWorkoutCutShort`) |
| A workout, or a set of lifts, goes on after the app was closed (iPhone) | yes | yes, later edits not | not proven (`testWorkoutComesBack`, `testLiftsComeBack`, `testRealWorkoutComesBack`) |
| The same on the watch | yes | yes, later edits not | never |
| One workout at a time: a second tap can't start another | yes | no | never |
| Hour labels on *Your week* in Sleep, short units on Body tiles, last date in *Enough sleep?* | yes | no | never |
| Ask as a named tab, *Getting to know you* wording, no verdict in Look back with too few nights, *Recovery means…* shrinking to *See why* | yes | no | never |
| App Store text ([Docs/app-store.md](Docs/app-store.md)) | yes | | |
| App Store pictures | no | | |

### What is left, in order

1. **Build it** for the iPhone and the watch, and fix what the compiler finds.
2. **Run the UI tests** (`PulseCoreUITests`, 24 walks). Start with `FirstOpenTests`, then the four workout walks named above. If `testHealthPartly`
   still hangs on Apple's sheet, check sharing only steps by hand.
3. **Open the first day four times**: months of data, a new watch, no watch, Health not shared (commands below). Read every word.
4. **Look at every screen** in light, dark and large text. On iOS 26 look at *Your week* in Sleep: its hour labels used to hide behind the first bar.
5. **Watch app**: every page, and a workout that comes back after the app was closed.
6. **Real iPhone and Apple Watch**: live heart rate, a workout in a pocket with the phone locked, Face ID, notifications, the camera for lab
   reports, background updates, Apple's on-device model in Ask, widgets, sending between phone and watch.
7. **App Store pictures**, with the captions in [Docs/app-store.md](Docs/app-store.md).
8. **Before publishing**: check that the name PulseCore is free as a trademark and in the App Store, write a privacy policy page (Apple asks every app for one),
   fill in Apple's privacy questions. Publishing is the owner's decision, never an agent's.

## 2. Setup on a Mac

Xcode 27, or Xcode 26.6 (both have built an earlier version). Deployment targets are iOS 26 and watchOS 26. Nothing to install.

```sh
git clone https://github.com/KrishnaSathvik/pulsecore.git
cd pulsecore
open PulseCore.xcodeproj
```

Choose the **PulseCore** scheme and an iPhone simulator, Run, then tap **See an example**. A simulator needs no signing. The PulseCore scheme builds the watch app and
widgets too; the **PulseCoreWatch** scheme runs the watch app alone.

### On your own iPhone

Each of these must be unique to your Apple team. `app.pulsecore` stands in all of them:

| What | Value | Where |
|---|---|---|
| iPhone app | `app.pulsecore.ios` | `project.pbxproj`, `PRODUCT_BUNDLE_IDENTIFIER` |
| Widgets | `app.pulsecore.ios.widgets` | the same |
| Watch app | `app.pulsecore.ios.watch` | the same |
| Watch widgets | `app.pulsecore.ios.watch.widgets` | the same |
| UI tests | `app.pulsecore.ios.uitests` | the same |
| The watch app's iPhone app | `app.pulsecore.ios` | `project.pbxproj`, `INFOPLIST_KEY_WKCompanionAppBundleIdentifier` |
| App group | `group.app.pulsecore` | four `Config/*.entitlements` files and `Shared/Glance.swift` |
| Name of the link type | `app.pulsecore.ios` | `Config/PulseCore-Info.plist` |

The watch and widget ids must keep starting with the iPhone app's id. Close Xcode, put your own name in for `com.example`, and change all of them at once:

```sh
sed -i '' 's/app\.pulsecore/com.example.pulsecore/g' PulseCore.xcodeproj/project.pbxproj Config/*.entitlements Config/PulseCore-Info.plist Shared/Glance.swift
```

Then pick your team under *Signing & Capabilities* for every target. `DEVELOPMENT_TEAM` is empty in the project.
From then on, use your own id in the `simctl` commands below.

### Build and test

```sh
# Calculations and sentences. No simulator needed, a minute or two.
swift test --package-path Packages/PulseEngine

# iPhone app, watch app, widgets and UI tests, build only
xcodebuild build-for-testing -project PulseCore.xcodeproj -scheme PulseCore -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO

# Every walk, or one. Use a simulator you have: xcrun simctl list devices available
xcodebuild test -project PulseCore.xcodeproj -scheme PulseCore -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
xcodebuild test -project PulseCore.xcodeproj -scheme PulseCore -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -only-testing:PulseCoreUITests/FirstOpenTests/testNoWatch
```

On GitHub, every push runs the engine tests on Linux. The Mac build there starts only by hand (Actions, build, Run workflow).

### Open the app in a certain state

Debug builds only, in *Edit Scheme, Run, Arguments*, or after `xcrun simctl launch booted app.pulsecore.ios`. All of it is in `PulseCore/Debug/Launch.swift`.

| Arguments | What you get |
|---|---|
| `-test -clean -case full` | First open with months of data. Also `learning` (a few nights), `newwatch`, `phone` (no watch), `refused` |
| `-test -clean -case phone -stand` | The same person, already past the start |
| `-test -example everyday` | The made-up person. Also `unusual`, `newcomer`, `pregnant`, `afterBirth`, `menopause` |
| `-test -example everyday -shot sleep` | Straight to one screen. Names are in `Gallery.all` |
| `-now 2026-12-30T07:24` | Pretends it is this time. Evening changes Today |
| `-test -clean -seed` | Writes two months of made-up data into the simulator's Health app first. Only on a simulator |
| `-test -tall` | Saves every whole screen as a picture in the app's `Documents/tall`. Add `-dark`, `-big` or `-only today,sleep` |
| `-nobar` | Leaves out the black example bar, for App Store pictures |
| `-example`, `-page 0` to `3`, `-run` | Watch app: made-up data, one page, a run that has started |

`-test` keeps its notes in a separate temporary place, `-clean` empties that place first.

```sh
# Every screen as a picture
xcrun simctl launch booted app.pulsecore.ios -test -tall
open "$(xcrun simctl get_app_container booted app.pulsecore.ios data)/Documents/tall"   # finished when a file named "done" appears
```

## 3. Map

| Folder | What it holds |
|---|---|
| `Packages/PulseEngine` | Every calculation and every sentence about a result. No UI and no HealthKit |
| `PulseCore/App` | Start of the app and the tabs (`PulseCoreApp`), state (`AppModel`), all screens by name (`Route`), files on disk (`Store`), reminders, lock and watch link (`Services`), Siri (`Shortcuts`) |
| `PulseCore/Health` | Reading Apple Health (`HealthReader`), recording a workout (`WorkoutSession`) |
| `PulseCore/Design` | Cards, tiles, rows and buttons (`Parts`), charts (`Charts`) |
| `PulseCore/Screens` | One file for each area |
| `Shared` | Colors (`Palette`), the small snapshot that widgets and the watch show (`Glance`) |
| `PulseCoreWidgets`, `PulseCoreWatch`, `PulseCoreWatchWidgets` | Widgets and Lock Screen workout, watch app, watch widgets |
| `PulseCoreUITests` | The walks, and the checks for VoiceOver names and very large text |

New files in these folders join their target by themselves. The app's own code runs on the main actor by default.

| To change | Go to |
|---|---|
| First open, setup, *what works today* | `Screens/StartFlow.swift` |
| Which of the four kinds of new user someone is | `HealthHas` and `has(…)` in the engine's `Analysis.swift` |
| Today, Recovery, *Something's different* | `Screens/TodayView.swift` |
| Sleep, heart, energy, movement | `Screens/BodyScreens.swift` |
| Weight, food, cycle, pregnancy, menopause, medicines | `Screens/LifeScreens.swift` |
| Training, strength, the live workout | `Screens/TrainingScreens.swift` |
| Journal, patterns, trying something for 2 weeks | `Screens/JournalScreens.swift` |
| Lab results | `Screens/LabScreens.swift`, and `Labs.swift` in the engine for names, explanations and reading a report |
| Look back and Ask | `Screens/LookAskScreens.swift`, and `LookBack.swift` and `Ask.swift` in the engine |
| A sentence about a result | `Words.swift` in the engine, not the screen |
| How recovery is weighed, nights needed | `Recovery.swift`, `Usual.need` in `Usual.swift` |
| Effort levels of a workout | `HeartLimits` in `Training.swift` |
| The habits someone starts with | `Habit.starter` in `Records.swift` |
| A new number from Apple Health | `Metric.swift`, `HealthReader.swift`, then `Docs/healthkit.md` |
| A new screen | `Route`, `ScreenFor` in `PulseCoreApp.swift`, and a `Shot` in `Gallery.all` so it gets a picture |
| Colors | `Tone` and `Ink` in `Shared/Palette.swift` |

What a person wrote is one protected file, `Records`. A new field there must be optional or have its own decoding, or older files stop opening;
`testOlderNotesStillOpen` guards that.

## 4. Rules

The twelve rules at the top of [PLAN.md](PLAN.md) hold for every screen. What matters most:

**The look is approved. Don't redesign it.** Each subject has one deep color, the same everywhere. A page is a colored field with the answer, then white cards (black in
dark mode). The chart fits the question, so charts differ. Use the parts in `Design` and the colors in `Palette`; add no new color for a subject that has one. Check light, dark
and large text.

**Plain words.** Write for someone who has never used a health app. The answer comes first, as a sentence. No lab or sports terms (no HRV, VO2 max, RMSSD, baseline, strain). A lab name such as
TSH always has a plain line under it. Apple's own result for a heart recording is shown as Apple wrote it. `testNoLabWordsAnywhere` looks for such words in the engine's sentences; screens have to be read.

**One name for each thing.** Recovery, Something's different, Look back, Check-in, Add to Body, Choose what you see, Try it for 2 weeks. Say *iPhone*, not *phone*, in the app.

**A clear start for four kinds of new user.** Any change to Today, Body or the start must work for all of them:

| Who | What they must see |
|---|---|
| Months of data from a watch | Recovery at once, and what it means |
| A new watch, or only a few nights | What works today, and how many nights are still needed. No verdict that needs more data |
| iPhone without a watch | Steps and what they can add. No empty sleep or heart tiles |
| Health not shared | How to share it, and what works without it. Apple doesn't tell apps that reading was refused, so never claim to know |

**Honest numbers.** A number stands next to what is usual for that person. Too little data says what is missing. Recovery, energy and stress are called estimates.
A pattern is never called a cause.

**Limits for health wording.** No diagnosis, no illness named as a possible reason, no promise to find, prevent or treat anything, no advice to start, stop or change a medicine. No claim about fertility or birth control.
Say when to call a doctor. No guilt, no streaks, no red warning for a slow day. Alcohol is never suggested as something to try.

**Private.** Health data never leaves the devices, the log or the tests. The repo is public: no real health data, keys or personal details. Examples are made up.

**Working.** Keep calculations in the engine, with a test. Run the engine tests before every commit, and the walks that touch what you changed. Don't say that something works until it was built and seen. Update PLAN.md when a
journey changes, and section 1 here every time.

**Left out on purpose:** see the end of PLAN.md. Ask the owner before adding any of it.
