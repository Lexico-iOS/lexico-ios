# lexico-ios

The native iPad app for **Lexico**, a learning product for children with dyslexia. It's built with SwiftUI.

The first feature is **Sound Safari**, a letter-sound game. The child reads a sentence one letter at a time, says each letter aloud, and the app checks it with Apple's Speech framework and shows a results summary at the end.

## Requirements

- Xcode 16 or later (the project uses file-system-synchronized groups)
- iOS / iPadOS 16.0 or later
- iPad only, landscape
- A real iPad for speech testing: the Simulator's microphone and speech recognition are unreliable

## Getting started

```bash
git clone https://github.com/Lexico-iOS/lexico-ios.git
cd lexico-ios
open SoundSafari.xcodeproj
```

1. Select the **SoundSafari** target, open **Signing & Capabilities**, and choose your own Team. Don't commit your Team ID.
2. Change the bundle identifier from the `com.example.*` placeholder if you need to run on a device.
3. Run on an iPad. Grant microphone and speech-recognition permission when asked.

Optional: add an image named `mascot` to `Assets.xcassets` to replace the drawn fox.

## Running tests

From Xcode: **Product › Test** (⌘U). From the command line:

```bash
xcodebuild test -project SoundSafari.xcodeproj -scheme SoundSafari \
  -destination 'platform=iOS Simulator,name=iPad (A16)' CODE_SIGNING_ALLOWED=NO
```

Change the simulator name to one listed by `xcrun simctl list devices available`.

## Project layout

```
SoundSafari/                 App sources (SwiftUI views, view model, speech service, assets)
SoundSafariTests/            XCTest unit tests
SoundSafari.xcodeproj/       Xcode project with the shared SoundSafari scheme
.github/workflows/ios-ci.yml SwiftLint, build and unit tests on every PR
docs/ARCHITECTURE.md         How the app is put together
```

## CI

Every pull request into `main` or `develop`, and every push to those branches, runs:

1. **SwiftLint** on Linux, using the official Docker image
2. **Build and unit tests** on a macOS runner with an iPad simulator. The `.xcresult` bundle is uploaded as an artifact.

Nothing is deployed or signed in CI yet. App Store delivery waits on signing, release approval and a decision about Fastlane.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Report security issues privately as described in [SECURITY.md](SECURITY.md).

## Licence

No licence has been chosen yet. All rights are reserved until the owners decide.
