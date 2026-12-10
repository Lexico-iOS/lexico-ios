// 19 · Letter Complete
// Figma: Frame 125 (page "version 2")
//
// "You learned D!" — the celebration at the end of the D lesson: slowly turning sun-rays, three
// stars popping in, falling confetti, the boy hopping next to a big green D tile, and the voice
// cheering. "Try again" replays the lesson; "Continue" goes back to the Learning Path, where D
// now shows as done.

import SwiftUI

struct LetterCompleteView: View {
    var letter: Character = "D"
    var word = "Dog"
    var onTryAgain: (() -> Void)? = nil
    var onContinue: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var speech = SpeechService.shared
    @State private var shown = false
    @State private var hop = 0
    @State private var spin = false

    var body: some View {
        GeometryReader { geo in
            let portrait = geo.size.height > geo.size.width
            let s = portrait ? min(geo.size.width / 1024, geo.size.height / 1366)
                             : min(geo.size.width / 1366, geo.size.height / 1024)
            ZStack {
                Color(hex: 0xF6F1E6).ignoresSafeArea()
                RoundedRectangle(cornerRadius: 44 * s, style: .continuous)
                    .fill(Palette.panel)
                    .padding(28 * s)
                    .ignoresSafeArea()

                // Big soft circle with slowly turning rays.
                ZStack {
                    Rays()
                        .fill(.white.opacity(0.35))
                        .frame(width: 900 * s, height: 900 * s)
                        .rotationEffect(.degrees(spin ? 360 : 0))
                        .animation(.linear(duration: 40).repeatForever(autoreverses: false), value: spin)
                    Circle().fill(Palette.circle).frame(width: 760 * s, height: 760 * s)
                }
                .mask(RoundedRectangle(cornerRadius: 44 * s, style: .continuous).padding(28 * s))

                Confetti(trigger: shown).allowsHitTesting(false)

                VStack(spacing: 0) {
                    stars(s)
                    HStack(alignment: .center, spacing: 30 * s) {
                        Image("BoyMascot")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 280 * s)
                            .keyframeAnimator(initialValue: 0.0, trigger: hop) { content, y in
                                content.offset(y: y)
                            } keyframes: { _ in
                                KeyframeTrack {
                                    CubicKeyframe(-40, duration: 0.22)
                                    CubicKeyframe(0, duration: 0.22)
                                    CubicKeyframe(-16, duration: 0.15)
                                    CubicKeyframe(0, duration: 0.15)
                                }
                            }
                            .accessibilityHidden(true)
                        letterTile(s)
                    }
                    .padding(.top, 6 * s)

                    Text("You learned \(String(letter))!")
                        .font(.system(size: TextSize.scaled(60 * s), weight: .heavy, design: .rounded))
                        .foregroundStyle(Palette.title)
                        .padding(.top, 18 * s)
                        .scaleEffect(shown ? 1 : 0.6)
                        .opacity(shown ? 1 : 0)
                        .animation(.spring(duration: 0.6, bounce: 0.45).delay(0.35), value: shown)

                    HStack(spacing: 12 * s) {
                        (Text(String(letter)).foregroundStyle(Palette.title) + Text(" for \(word)").foregroundStyle(Palette.ink))
                            .font(.system(size: TextSize.scaled(26 * s), weight: .bold, design: .rounded))
                        Button { speech.say("\(letter) for \(word.lowercased()).") } label: {
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.system(size: TextSize.scaled(18 * s), weight: .bold))
                                .foregroundStyle(Palette.blue)
                                .frame(width: 52 * s, height: 52 * s)
                                .background(Circle().fill(Palette.blueSoft))
                        }
                        .buttonStyle(Squish())
                        .accessibilityLabel("Hear: \(String(letter)) for \(word)")
                    }
                    .padding(.top, 8 * s)

                    HStack(spacing: 18 * s) {
                        statPill(icon: "star.fill", tint: Color(hex: 0xF2B93B), value: "+20", label: "points", s: s)
                        statPill(icon: "checkmark.seal.fill", tint: Palette.green, value: "3", label: "stars earned", s: s)
                    }
                    .padding(.top, 26 * s)
                    .opacity(shown ? 1 : 0)
                    .offset(y: shown ? 0 : 20 * s)
                    .animation(.spring(duration: 0.6).delay(0.6), value: shown)

                    HStack(spacing: 22 * s) {
                        Button(action: tryAgain) {
                            Label("Try again", systemImage: "pencil")
                                .font(.system(size: TextSize.scaled(22 * s), weight: .heavy, design: .rounded))
                                .foregroundStyle(Palette.ink)
                                .frame(width: 250 * s, height: 76 * s)
                                .background(
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 20 * s, style: .continuous).fill(Color(hex: 0xE2D9C3)).offset(y: 6 * s)
                                        RoundedRectangle(cornerRadius: 20 * s, style: .continuous).fill(Color(hex: 0xFFFDF6))
                                    }
                                )
                        }
                        .buttonStyle(Squish())
                        Button(action: continueTapped) {
                            Text("Continue")
                                .font(.system(size: TextSize.scaled(24 * s), weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(width: 324 * s, height: 76 * s)
                                .background(
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 20 * s, style: .continuous).fill(Color(hex: 0x5F8A4C)).offset(y: 6 * s)
                                        RoundedRectangle(cornerRadius: 20 * s, style: .continuous).fill(Color(hex: 0x8DB873))
                                    }
                                )
                        }
                        .buttonStyle(Squish())
                        .phaseAnimator([0.0, 1.0]) { content, p in content.scaleEffect(1 + 0.04 * p) } animation: { _ in .easeInOut(duration: 1) }
                    }
                    .padding(.top, 34 * s)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: shown)
        .task {
            LearningProgress.shared.complete(letter)
            try? await Task.sleep(for: .seconds(0.2))
            shown = true
            spin = true
            hop += 1
            speech.say("Hooray! You learned the letter \(letter)! \(letter) for \(word.lowercased()).")
        }
        .onDisappear { speech.stop() }
    }

    private func stars(_ s: CGFloat) -> some View {
        HStack(alignment: .bottom, spacing: 26 * s) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: "star.fill")
                    .font(.system(size: TextSize.scaled((i == 1 ? 78 : 58) * s)))
                    .foregroundStyle(LinearGradient(colors: [Color(hex: 0xFFD860), Color(hex: 0xF2A93B)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: Color(hex: 0xC98A1C).opacity(0.4), radius: 0, y: 4 * s)
                    .offset(y: i == 1 ? -16 * s : 0)
                    .scaleEffect(shown ? 1 : 0.1)
                    .rotationEffect(.degrees(shown ? 0 : -60))
                    .opacity(shown ? 1 : 0)
                    .animation(.spring(duration: 0.6, bounce: 0.55).delay(0.15 + Double(i) * 0.18), value: shown)
            }
        }
    }

    private func letterTile(_ s: CGFloat) -> some View {
        Text(String(letter))
            .font(.system(size: TextSize.scaled(96 * s), weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: 140 * s, height: 150 * s)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 28 * s, style: .continuous).fill(Color(hex: 0x5F8A4C)).offset(y: 8 * s)
                    RoundedRectangle(cornerRadius: 28 * s, style: .continuous).fill(Color(hex: 0x8DB873))
                }
            )
            .rotationEffect(.degrees(shown ? 6 : -20))
            .scaleEffect(shown ? 1 : 0.3)
            .animation(.spring(duration: 0.7, bounce: 0.5).delay(0.25), value: shown)
    }

    private func statPill(icon: String, tint: Color, value: String, label: String, s: CGFloat) -> some View {
        HStack(spacing: 12 * s) {
            Image(systemName: icon).font(.system(size: TextSize.scaled(26 * s))).foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 0) {
                Text(value).font(.system(size: TextSize.scaled(22 * s), weight: .heavy, design: .rounded)).foregroundStyle(Palette.ink)
                Text(label).font(.system(size: TextSize.scaled(14 * s), weight: .semibold)).foregroundStyle(Color(hex: 0x7C7A70))
            }
        }
        .padding(.horizontal, 22 * s)
        .frame(height: 84 * s)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 20 * s, style: .continuous).fill(Color(hex: 0xE2D9C3)).offset(y: 5 * s)
                RoundedRectangle(cornerRadius: 20 * s, style: .continuous).fill(Color(hex: 0xFFFDF6))
            }
        )
    }

    private func tryAgain() {
        speech.stop()
        if let onTryAgain { onTryAgain() } else { dismiss() }
    }

    private func continueTapped() {
        speech.stop()
        if let onContinue { onContinue() } else { dismiss() }
    }
}

/// Sun-rays: wedges around the centre.
private struct Rays: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY), radius = r.width / 2
        for i in 0..<16 {
            let a = Double(i) / 16 * 2 * .pi
            p.move(to: c)
            p.addLine(to: CGPoint(x: c.x + cos(a - 0.08) * radius, y: c.y + sin(a - 0.08) * radius))
            p.addLine(to: CGPoint(x: c.x + cos(a + 0.08) * radius, y: c.y + sin(a + 0.08) * radius))
            p.closeSubpath()
        }
        return p
    }
}

/// Confetti that drifts down once when the screen appears.
private struct Confetti: View {
    let trigger: Bool
    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(0..<28, id: \.self) { i in
                    Piece(index: i, size: geo.size, go: trigger)
                }
            }
        }
        .ignoresSafeArea()
    }

    private struct Piece: View {
        let index: Int
        let size: CGSize
        let go: Bool
        var body: some View {
            let x = size.width * (0.05 + 0.9 * CGFloat((index * 41) % 28) / 27)
            RoundedRectangle(cornerRadius: 3)
                .fill([Color(hex: 0xF2B93B), Color(hex: 0x8DB873), Color(hex: 0xEE7B72), Color(hex: 0x7BAEE5)][index % 4])
                .frame(width: 12, height: 20)
                .rotationEffect(.degrees(go ? Double(index * 47) : 0))
                .position(x: x, y: go ? size.height + 40 : -40)
                .animation(.easeIn(duration: 2.4 + Double(index % 5) * 0.3).delay(Double(index % 7) * 0.12), value: go)
        }
    }
}

private struct Squish: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(duration: 0.2, bounce: 0.4), value: configuration.isPressed)
    }
}

private enum Palette {
    static let panel = Color(hex: 0xE2EDD9)
    static let circle = Color(hex: 0xEDF4E7)
    static let title = Color(hex: 0x4E7A3E)
    static let green = Color(hex: 0x6BA35A)
    static let ink = Color(hex: 0x2B2B2B)
    static let blue = Color(hex: 0x4A7BC8)
    static let blueSoft = Color(hex: 0xDDE8F5)
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { LetterCompleteView() }
}
