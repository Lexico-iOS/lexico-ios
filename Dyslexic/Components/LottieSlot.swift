import SwiftUI
#if canImport(Lottie)
import Lottie
#endif

/// A place for a Lottie animation.
///
/// How to turn it on:
/// 1. Add the Lottie package once: Xcode → File → Add Package Dependencies…
///    → https://github.com/airbnb/lottie-spm → add the "Lottie" library to the Dyslexic target.
/// 2. Put the animation file in `Dyslexic/Resources/Animations/`, named exactly as `name`
///    (for the story: `danny_dog.json`).
///
/// That's all: this view plays the animation (looping) as soon as both are there.
/// Until then it shows `placeholder`, so the screen still looks finished.
struct LottieSlot<Placeholder: View>: View {
    /// File name without ".json".
    let name: String
    @ViewBuilder var placeholder: () -> Placeholder

    var body: some View {
        #if canImport(Lottie)
        if Bundle.main.url(forResource: name, withExtension: "json") != nil {
            LottieView(animation: .named(name))
                .playing(loopMode: .loop)
                .resizable()
                .scaledToFit()
                .accessibilityHidden(true)
        } else {
            placeholder()
        }
        #else
        placeholder()
        #endif
    }
}
