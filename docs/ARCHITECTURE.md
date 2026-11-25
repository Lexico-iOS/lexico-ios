# Architecture

## Overview

The app is a single SwiftUI target using **MVVM**:

| Layer | Type | Responsibility |
|---|---|---|
| Entry | `SoundSafariApp`, `ContentView` | App lifecycle and root view |
| Views | `SoundSafariView`, `SoundSafariResultView`, `SoundSafariComponents` | Layout, animation, accessibility. No business logic |
| View model | `SoundSafariViewModel` (`@MainActor`, `ObservableObject`) | Splits the sentence into letter targets, tracks progress, evaluates each answer, exposes the UI state (`MicState`, `WordState`) |
| Service | `SpeechManager` (`@MainActor`, `ObservableObject`) | Microphone and speech permissions, `AVAudioEngine` and `SFSpeechRecognizer` lifecycle, timeouts, interruptions, mapping a transcript to a letter (`identifyLetter`) |
| Models | `SoundSafariAttempt`, `SentenceWord`, `LetterTarget` | Plain value types |

## Data flow

1. The view calls `micTapped()` on the view model.
2. The view model starts `SpeechManager` and remembers which letter is being recorded.
3. `SpeechManager` reports exactly one `SpeechRecognitionOutcome` per recording, through `onRecognitionComplete`.
4. The view model ignores stale results, records one `SoundSafariAttempt` per letter, and advances.
5. When the last letter is done, `isCompleted` switches the view to the results screen.

## Data handling

Attempts are kept **in memory only**. Nothing is persisted or sent to a Lexico server. Audio goes only to Apple's Speech framework (see the open issue on on-device recognition below).

## Known gaps

These were deliberately left out until the product needs them:

- **Server-based speech recognition.** `SFSpeechRecognizer` doesn't set `requiresOnDeviceRecognition`, so a child's voice may be sent to Apple's servers. This needs a product and privacy decision.
- **No persistence or networking layer yet.** Add one when a feature needs it, and document the choice in an ADR in `lexico-docs`.
- **No dependency injection seam for `SpeechManager`.** The view model creates it directly, so flows that depend on recognition can't be unit-tested yet. The first feature that needs those tests should introduce a protocol.
- **No UI tests.** The core flow needs a real microphone.
- **The project and target are named `SoundSafari`, not `Lexico`.** Rename them when Lexico grows beyond this one feature.
