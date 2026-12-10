// 06 · Letter Intro
// Figma: Frame 104 (page "version 2")
//
// Meet the letter D.
// • Left: a big "D d" (green, the letter of the day). Tap either letter to hear its name;
//   the round speaker under them plays the letter's sound, "duh".
// • Right: the boy asks "Can you say Dog?" (tap the bubble to hear it), and the word card shows
//   the dog, "Dog" (D in green) and "D for Dog"; its speaker says "D for dog".
// • On opening, the voice walks through it once, lighting up each part as it is spoken:
//   "This is the letter D." → "D says duh." → "D for dog." → "Can you say dog?"
//   Any tap stops the walk-through and plays what was tapped.
// • "Let's play!" goes on to Listen & Match.
//
// Dog picture: add a clean (un-watermarked) image to Assets named "DogPicture" and it is used
// automatically; until then a friendly placeholder is shown.

import SwiftUI
import UIKit

struct LetterIntroView: View {
    /// Called by "Let's play!" (used by the learning journey). Without it, it opens Listen & Match.
    var onFinish: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var speech = SpeechService.shared

    /// Which part the voice is talking about (it gets a soft glow and a little lift).
    @State private var focus: Part?
    @State private var flow: Task<Void, Never>?
    @State private var bounceBig = 0
    @State private var bounceSmall = 0
    @State private var bubbleShown = false
    @State private var introDone = false

    enum Part { case letters, sound, word, bubble }

    private static let letterName = "D."
    private static let letterSound = "duh."
    private static let wordLine = "D for dog."
    private static let dogLine = "Dog."
    private static let question = "Can you say dog?"
    private static let introLines = ["This is the letter D.", "D says duh.", wordLine, question]

    private static let dogPicture = UIImage(named: "DogPicture")

    var body: some View {
        GeometryReader { geo in
            let portrait = geo.size.height > geo.size.width
            let s = portrait ? min(geo.size.width / 1024, geo.size.height / 1366)
                             : min(geo.size.width / 1366, geo.size.height / 1024)
            ZStack {
                Palette.background.ignoresSafeArea()
                // Soft green shape behind the letter card, as in Figma.
                Circle()
                    .fill(Palette.cardGreen.opacity(0.7))
                    .frame(width: 620 * s, height: 620 * s)
                    .position(x: -150 * s, y: geo.size.height * 0.62)

                if portrait {
                    // Portrait: letters on top, then the boy with his question, the word card and
                    // "Let's play!" stacked underneath.
                    ZStack(alignment: .topLeading) {
                        backButton(s).offset(x: 36 * s, y: 52 * s)
                        letterCard(s, size: CGSize(width: 896, height: 560), circle: 470, font: 320)
                            .offset(x: 64 * s, y: 130 * s)
                        boy(s).offset(x: 110 * s, y: 712 * s)
                        bubble(s).offset(x: 290 * s, y: 808 * s)
                        wordCard(s, size: CGSize(width: 896, height: 220)).offset(x: 64 * s, y: 1004 * s)
                        playButton(s).offset(x: 630 * s, y: 1248 * s)
                    }
                    .frame(width: 1024 * s, height: 1366 * s, alignment: .topLeading)
                } else {
                    ZStack(alignment: .topLeading) {
                        backButton(s).offset(x: 38 * s, y: 66 * s)
                        letterCard(s, size: CGSize(width: 653, height: 803), circle: 552, font: 390)
                            .offset(x: 74 * s, y: 161 * s)
                        boy(s).offset(x: 832 * s, y: 52 * s)
                        bubble(s).offset(x: 985 * s, y: 217 * s)
                        wordCard(s, size: CGSize(width: 565, height: 468)).offset(x: 775 * s, y: 379 * s)
                        playButton(s).offset(x: 1013 * s, y: 895 * s)
                    }
                    .frame(width: 1366 * s, height: 1024 * s, alignment: .topLeading)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
        .task { await introduce() }
        .onDisappear {
            flow?.cancel()
            speech.stop()
        }
    }

    // MARK: - Left: the letters

    private func letterCard(_ s: CGFloat, size: CGSize, circle: CGFloat, font: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 40 * s, style: .continuous)
                .fill(Palette.cardGreen)

            Text("TAP THE LETTER TO HEAR IT")
                .font(.system(size: TextSize.scaled(14 * s), weight: .heavy, design: .rounded))
                .tracking(1.2 * s)
                .foregroundStyle(Palette.green)
                .padding(.leading, 28 * s)
                .padding(.top, 32 * s)

            ZStack {
                Circle()
                    .fill(Palette.circle)
                    .frame(width: circle * s, height: circle * s)
                    .overlay(
                        Circle()
                            .strokeBorder(Palette.green.opacity(focus == .letters ? 0.35 : 0), lineWidth: 6 * s)
                    )

                HStack(alignment: .lastTextBaseline, spacing: 6 * s) {
                    Button { tapLetter(capital: true) } label: { capitalD(s, font: font) }
                        .buttonStyle(.plain)
                        .keyframeAnimator(initialValue: 1.0, trigger: bounceBig) { $0.scaleEffect($1, anchor: .bottom) } keyframes: { _ in
                            KeyframeTrack {
                                CubicKeyframe(1.12, duration: 0.14)
                                CubicKeyframe(0.96, duration: 0.14)
                                CubicKeyframe(1.0, duration: 0.16)
                            }
                        }
                        .accessibilityLabel("Capital D. Tap to hear it.")
                    Button { tapLetter(capital: false) } label: {
                        Text("d")
                            .font(.system(size: TextSize.scaled(font * s), weight: .bold))
                            .foregroundStyle(Palette.darkGreen)
                    }
                    .buttonStyle(.plain)
                    .keyframeAnimator(initialValue: 1.0, trigger: bounceSmall) { $0.scaleEffect($1, anchor: .bottom) } keyframes: { _ in
                            KeyframeTrack {
                                CubicKeyframe(1.12, duration: 0.14)
                                CubicKeyframe(0.96, duration: 0.14)
                                CubicKeyframe(1.0, duration: 0.16)
                            }
                        }
                    .accessibilityLabel("Small d. Tap to hear it.")
                }
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .frame(width: circle * 0.85 * s, height: circle * 0.6 * s)
                .offset(y: -circle * 0.04 * s)
                .scaleEffect(focus == .letters ? 1.05 : 1)

                soundButton(s)
                    .offset(y: circle * 0.37 * s)
            }
            .frame(width: size.width * s, height: size.height * s)
            .offset(y: 10 * s)
        }
        .frame(width: size.width * s, height: size.height * s)
        .animation(.spring(duration: 0.5, bounce: 0.3), value: focus)
    }

    /// Light green capital D with a darker green edge, as in Figma.
    private func capitalD(_ s: CGFloat, font: CGFloat) -> some View {
        ZStack {
            Text("D")
                .font(.system(size: TextSize.scaled(font * s), weight: .bold))
                .foregroundStyle(Palette.darkGreen)
                .offset(x: -font * 0.028 * s, y: font * 0.008 * s)
            Text("D")
                .font(.system(size: TextSize.scaled(font * s), weight: .bold))
                .foregroundStyle(Palette.lightGreen)
        }
    }

    /// Round speaker that plays the letter's sound ("duh").
    private func soundButton(_ s: CGFloat) -> some View {
        let active = focus == .sound
        return Button { tap(.sound, line: Self.letterSound) } label: {
            Image(systemName: "speaker.wave.2.fill")
                .font(.system(size: TextSize.scaled(34 * s), weight: .bold))
                .foregroundStyle(Palette.green)
                .symbolEffect(.variableColor.iterative, options: .repeating, isActive: active)
                .frame(width: 96 * s, height: 96 * s)
                .background(Circle().fill(.white))
                .overlay(Circle().strokeBorder(Palette.green.opacity(active ? 0.55 : 0.15), lineWidth: (active ? 5 : 2) * s))
                .shadow(color: Palette.green.opacity(0.2), radius: 10 * s, y: 4 * s)
                .scaleEffect(active ? 1.12 : 1)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Hear the sound of D")
    }

    // MARK: - Right: boy, bubble, word card, play

    private func boy(_ s: CGFloat) -> some View {
        Image("BoyMascot")
            .resizable()
            .scaledToFit()
            .frame(height: 276 * s)
            .phaseAnimator([0.0, 1.0]) { content, phase in
                content.offset(y: -4 * s * phase)
            } animation: { _ in .easeInOut(duration: 1.6) }
            .accessibilityHidden(true)
    }

    private func bubble(_ s: CGFloat) -> some View {
        let active = focus == .bubble
        return Button { tap(.bubble, line: Self.question) } label: {
            HStack(spacing: 0) {
                Text("Can you say ")
                    .foregroundStyle(Palette.ink)
                + Text("Dog?")
                    .foregroundStyle(Palette.green)
            }
            .font(.system(size: TextSize.scaled(28 * s), weight: .bold, design: .rounded))
            .frame(width: 358 * s, height: 90 * s)
            .background(
                BubbleShape(tail: 22 * s)
                    .fill(.white)
                    .shadow(color: .black.opacity(active ? 0.12 : 0.06), radius: (active ? 14 : 8) * s, y: 4 * s)
            )
            .scaleEffect(bubbleShown ? (active ? 1.06 : 1) : 0.6, anchor: .leading)
            .opacity(bubbleShown ? 1 : 0)
        }
        .buttonStyle(PressStyle())
        .animation(.spring(duration: 0.45, bounce: 0.45), value: bubbleShown)
        .animation(.spring(duration: 0.4, bounce: 0.3), value: active)
        .accessibilityLabel("Can you say dog?")
    }

    private func wordCard(_ s: CGFloat, size: CGSize) -> some View {
        let active = focus == .word
        return ZStack {
            RoundedRectangle(cornerRadius: 34 * s, style: .continuous)
                .fill(Palette.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 34 * s, style: .continuous)
                        .strokeBorder(active ? Palette.green.opacity(0.5) : Palette.cardBorder, lineWidth: (active ? 4 : 2) * s)
                )
                .shadow(color: .black.opacity(0.04), radius: 10 * s, y: 4 * s)

            HStack(spacing: 28 * s) {
                Button { tap(.word, line: Self.dogLine) } label: { dogTile(s) }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Dog. Tap to hear it.")

                VStack(alignment: .leading, spacing: 10 * s) {
                    (Text("D").foregroundStyle(Palette.green) + Text("og").foregroundStyle(Palette.ink))
                        .font(.system(size: TextSize.scaled(60 * s), weight: .heavy, design: .rounded))
                    (Text("D").foregroundStyle(Palette.green) + Text(" for Dog").foregroundStyle(Palette.secondary))
                        .font(.system(size: TextSize.scaled(26 * s), weight: .bold, design: .rounded))
                }
                .accessibilityElement(children: .combine)

                Spacer(minLength: 0)

                Button { tap(.word, line: Self.wordLine) } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: TextSize.scaled(22 * s), weight: .bold))
                        .foregroundStyle(Palette.blue)
                        .symbolEffect(.variableColor.iterative, options: .repeating, isActive: active)
                        .frame(width: 64 * s, height: 64 * s)
                        .background(Circle().fill(Palette.blueSoft))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Hear: D for dog")
            }
            .padding(.leading, 36 * s)
            .padding(.trailing, 30 * s)
        }
        .frame(width: size.width * s, height: size.height * s)
        .scaleEffect(active ? 1.02 : 1)
        .animation(.spring(duration: 0.4, bounce: 0.3), value: active)
    }

    private func dogTile(_ s: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 30 * s, style: .continuous)
            .fill(Palette.cardGreen)
            .frame(width: 180 * s, height: 180 * s)
            .overlay {
                if let dog = Self.dogPicture {
                    Image(uiImage: dog)
                        .resizable()
                        .scaledToFit()
                        .padding(6 * s)
                } else {
                    Text("🐕")
                        .font(.system(size: TextSize.scaled(110 * s)))
                }
            }
    }

    private func playButton(_ s: CGFloat) -> some View {
        Group {
            if let onFinish {
                Button {
                    stopIntro()
                    speech.stop()
                    onFinish()
                } label: {
            Text("Let's play!")
                .font(.system(size: TextSize.scaled(30 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 330 * s, height: 82 * s)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
                            .fill(Palette.buttonShade)
                            .offset(y: 8 * s)
                        RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
                            .fill(Palette.button)
                    }
                )
        }
            } else {
                NavigationLink {
                    ListenMatchView()
                } label: {
            Text("Let's play!")
                .font(.system(size: TextSize.scaled(30 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 330 * s, height: 82 * s)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
                            .fill(Palette.buttonShade)
                            .offset(y: 8 * s)
                        RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
                            .fill(Palette.button)
                    }
                )
        }
            }
        }
        .buttonStyle(PressStyle())
        // Once the walk-through has finished, the button breathes gently to invite a tap.
        .phaseAnimator(introDone ? [0.0, 1.0] : [0.0]) { content, phase in
            content.scaleEffect(1 + 0.04 * phase)
        } animation: { _ in .easeInOut(duration: 1.0) }
        .simultaneousGesture(TapGesture().onEnded { stopIntro(); speech.stop() })
    }

    private func backButton(_ s: CGFloat) -> some View {
        Button { dismiss() } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: TextSize.scaled(24 * s), weight: .bold))
                .foregroundStyle(Palette.ink)
                .frame(width: 64 * s, height: 64 * s)
                .background(RoundedRectangle(cornerRadius: 18 * s, style: .continuous).fill(.white))
                .overlay(RoundedRectangle(cornerRadius: 18 * s, style: .continuous).strokeBorder(Palette.cardBorder, lineWidth: 1.5 * s))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Back")
    }

    // MARK: - Voice

    /// The walk-through when the screen opens.
    private func introduce() async {
        speech.prefetch(lines: Self.introLines + [Self.letterName, Self.letterSound, Self.dogLine])
        try? await Task.sleep(for: .seconds(0.6))
        guard !Task.isCancelled else { return }
        flow = Task {
            let steps: [(Part, String)] = [(.letters, Self.introLines[0]), (.sound, Self.introLines[1]),
                                           (.word, Self.introLines[2]), (.bubble, Self.introLines[3])]
            for (part, line) in steps {
                guard !Task.isCancelled else { return }
                if part == .bubble { bubbleShown = true }
                if part == .letters { bounceBig += 1; bounceSmall += 1 }
                focus = part
                speech.say(line)
                await waitForSpeech()
                try? await Task.sleep(for: .seconds(0.35))
            }
            guard !Task.isCancelled else { return }
            focus = nil
            introDone = true
        }
    }

    private func stopIntro() {
        flow?.cancel()
        flow = nil
        bubbleShown = true
        introDone = true
    }

    private func tapLetter(capital: Bool) {
        if capital { bounceBig += 1 } else { bounceSmall += 1 }
        tap(.letters, line: Self.letterName)
    }

    /// Plays what was tapped (stopping the walk-through) and lights that part while it speaks.
    private func tap(_ part: Part, line: String) {
        stopIntro()
        focus = part
        speech.say(line)
        flow = Task {
            await waitForSpeech()
            guard !Task.isCancelled else { return }
            focus = nil
        }
    }

    private func waitForSpeech() async {
        try? await Task.sleep(for: .milliseconds(250))
        var waited = 0
        while speech.isBusy, waited < 100, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
            waited += 1
        }
    }
}

// MARK: - Pieces

/// Speech bubble with a small tail on the left, pointing at the boy.
private struct BubbleShape: Shape {
    var tail: CGFloat
    func path(in rect: CGRect) -> Path {
        var p = Path(roundedRect: rect, cornerRadius: rect.height / 2, style: .continuous)
        p.move(to: CGPoint(x: rect.minX + 6, y: rect.midY - tail * 0.55))
        p.addLine(to: CGPoint(x: rect.minX - tail * 0.9, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.minX + 6, y: rect.midY + tail * 0.55))
        p.closeSubpath()
        return p
    }
}

private struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(duration: 0.2, bounce: 0.4), value: configuration.isPressed)
    }
}

private enum Palette {
    static let background = Color(hex: 0xF6F4EC)
    static let cardGreen = Color(hex: 0xE3EBD9)
    static let circle = Color(hex: 0xEEF3E8)
    static let lightGreen = Color(hex: 0x93BC77)
    static let green = Color(hex: 0x5B8A45)
    static let darkGreen = Color(hex: 0x557D40)
    static let ink = Color(hex: 0x2B2B2B)
    static let secondary = Color(hex: 0x6B6B6B)
    static let card = Color(hex: 0xFDFCF7)
    static let cardBorder = Color(hex: 0xE5E1D6)
    static let blue = Color(hex: 0x4A7BC8)
    static let blueSoft = Color(hex: 0xDDE8F5)
    static let button = Color(hex: 0x94BB7E)
    static let buttonShade = Color(hex: 0x5F8A4C)
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { LetterIntroView() }
}
