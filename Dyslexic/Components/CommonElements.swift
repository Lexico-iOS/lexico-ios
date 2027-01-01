import SwiftUI

/// The look of the team's Figma file for four games:
/// - Lilac (warm-up): Tap the Letter (frame 927:4325) and Sound Safari (frame 939:4358).
/// - Cream (lesson): Listen & Match (frame 920:2368) and Bubble Pop (frame 920:2383).
/// Figma draws every screen on 1366 × 1024 points. `DesignCanvas` lays a screen out in those points and scales it to
/// fit the iPad; the backgrounds stretch to the screen's edges.
enum Figma {
    static let width: CGFloat = 1366
    static let height: CGFloat = 1024

    // Lilac: warm-up games
    static let lilacTop = Color(hex: 0xF5F3FF)
    static let lilacBottom = Color(hex: 0xE9E7FF)
    static let safariTop = Color(hex: 0xF8F4FF)
    static let safariBottom = Color(hex: 0xEDE6FF)
    static let band = Color(hex: 0xE7E2FA)
    static let bunting = Color(hex: 0xD3A8D9)
    static let flag = Color(hex: 0xD6A7D8)
    static let ground = Color(hex: 0xD8CFF6)
    static let stage = Color(hex: 0xCBA5D7)
    static let hillBack = Color(hex: 0xDCD1FA)
    static let hillFront = Color(hex: 0xCBB9F3)
    static let tileFace = Color(hex: 0xFFFDFA)
    static let tileBorder = Color(hex: 0xD7C9EE)
    static let tileLetter = Color(hex: 0x5B477F)
    static let speaker = Color(hex: 0x8770C6)
    static let pillFace = Color(hex: 0xFFFAF5)
    static let pillBorder = Color(hex: 0x9C85CF)
    static let pillText = Color(hex: 0x67569D)
    static let lilacInk = Color(hex: 0x4D426D)
    static let safariInk = Color(hex: 0x4E3B83)
    static let safariInk2 = Color(hex: 0x84779B)
    static let cardBorder = Color(hex: 0xE4D8F7)
    static let wordGrey = Color(hex: 0xA69AB9)
    static let wordNow = Color(hex: 0xA596C9)
    static let letterNow = Color(hex: 0x513D91)
    static let glowBorder = Color(hex: 0xF1BD64)
    static let glowFill = Color(hex: 0xFFF0C9)
    static let chip = Color(hex: 0xEEE7FF)
    static let chipText = Color(hex: 0x765AB6)
    static let mic = Color(hex: 0x8A68D1)
    static let micInner = Color(hex: 0x9E7BE2)
    static let done = Color(hex: 0x3BAA4C)

    // Cream: lesson games
    static let creamTop = Color(hex: 0xFAF6EC)
    static let creamBottom = Color(hex: 0xF8F2E5)
    static let creamInk = Color(hex: 0x303B34)
    static let creamInk2 = Color(hex: 0x89958D)
    static let creamTrack = Color(hex: 0xF2ECDF)
    static let creamFace = Color(hex: 0xFFFDF8)
    static let creamLine = Color(hex: 0xE7DDC9)
    static let creamSlot = Color(hex: 0xF5EDDD)
    static let creamSlotLine = Color(hex: 0xE6DDC9)
    static let okGreen = Color(hex: 0x80BF69)
    static let okGreenLip = Color(hex: 0x5E9A4C)
    static let okGreenDark = Color(hex: 0x397B36)
    static let okText = Color(hex: 0x377B38)
    static let okPanel = Color(hex: 0xDFF0D4)
    static let okPanelLine = Color(hex: 0x83BD68)
    static let okTileFace = Color(hex: 0xE5FDDB)
    static let okTileLine = Color(hex: 0x56C42E)
    static let okTileLip = Color(hex: 0x96BE98)
    static let okTileLetter = Color(hex: 0x49A76B)
    static let sky = Color(hex: 0x6BB5E9)
    static let skyLip = Color(hex: 0x388FC8)
    static let skySoft = Color(hex: 0xDCEFFC)
    static let starFill = Color(hex: 0xFFC52F)
    static let starLine = Color(hex: 0xD99C13)
    static let nowFill = Color(hex: 0xFFF0BF)
    static let nowLip = Color(hex: 0xE9B23A)
    static let keyLine = Color(hex: 0xE9ECE6)
    static let keyLip = Color(hex: 0xE6E8E2)
    static let keyIcon = Color(hex: 0x515A54)
    static let oops = Color(hex: 0xF08A3C)
    static let oopsSoft = Color(hex: 0xFFEBDD)
    static let hint = Color(hex: 0xFFC83D)
    static let disabled = Color(hex: 0xE4E6EA)
    static let disabledLip = Color(hex: 0xC9CDD4)

    /// Letters on tiles and bubbles (Figma uses Inter Bold). Display letters keep their size (see TextSize).
    static func letter(_ size: CGFloat) -> Font {
        .system(size: TextSize.scaled(size), weight: .bold)
    }

    /// Figma's Inter text, drawn in SF Pro.
    static func text(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: TextSize.scaled(size), weight: weight)
    }

    /// Figma's Nunito text (Sound Safari), drawn in SF Pro Rounded.
    static func rounded(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: TextSize.scaled(size), weight: weight, design: .rounded)
    }
}

// MARK: - Canvas

/// Lays `content` out on Figma's 1366 × 1024 points (top-left origin), scaled to fit the screen and centred.
/// Empty parts of the canvas let taps through to what is underneath.
struct DesignCanvas<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) { content }
                .frame(width: Figma.width, height: Figma.height, alignment: .topLeading)
                .scaleEffect(Self.scale(for: geo.size))
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
    }

    static func scale(for size: CGSize) -> CGFloat {
        min(size.width / Figma.width, size.height / Figma.height)
    }
}

extension View {
    /// Puts the view's top-left corner at (x, y) on the design canvas.
    func place(_ x: CGFloat, _ y: CGFloat) -> some View {
        offset(x: x, y: y)
    }
}

/// A path drawn in Figma's own coordinates (`box`), stretched to fill `rect`.
private func stretch(_ path: Path, from box: CGSize, to rect: CGRect) -> Path {
    path.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY)
        .scaledBy(x: rect.width / box.width, y: rect.height / box.height))
}

// MARK: - Backgrounds

/// Tap the Letter: lilac, a band with bunting at the top and a scalloped ground at the bottom.
struct LilacBackground: View {
    var body: some View {
        GeometryReader { geo in
            let s = DesignCanvas<EmptyView>.scale(for: geo.size)
            let w = geo.size.width
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [Figma.lilacTop, Figma.lilacBottom], startPoint: .topLeading, endPoint: .bottom)
                BandShape().fill(Figma.band.opacity(0.6)).frame(width: w, height: 215 * s)
                BuntingString().stroke(Figma.bunting, lineWidth: 2).frame(width: w, height: 119 * s)
                // Flags (x, y of the top-left corner on the 1366-wide design)
                ForEach(Array(Self.flags.enumerated()), id: \.offset) { _, spot in
                    FlagShape().fill(Figma.flag.opacity(0.9))
                        .frame(width: 39 * s, height: 43 * s)
                        .offset(x: spot.x / Figma.width * w, y: spot.y * s)
                }
                ForEach(Array(Self.sparkles.enumerated()), id: \.offset) { _, spot in
                    SparkleShape().stroke(Figma.bunting.opacity(0.8), lineWidth: 2)
                        .frame(width: 25 * s, height: 26 * s)
                        .offset(x: spot.x / Figma.width * w, y: spot.y * s)
                }
                ScallopShape(period: 58.5 * s).fill(Figma.ground)
                    .frame(width: w, height: 92 * s)
                    .offset(y: geo.size.height - 92 * s)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static let flags: [CGPoint] = [CGPoint(x: 185, y: 116), CGPoint(x: 307, y: 84),
                                           CGPoint(x: 1025, y: 97), CGPoint(x: 1171, y: 145)]
    private static let sparkles: [CGPoint] = [CGPoint(x: 143, y: 74), CGPoint(x: 236, y: 101),
                                              CGPoint(x: 963, y: 62), CGPoint(x: 1119, y: 118)]
}

/// Sound Safari: lilac with two hills at the bottom.
struct SafariBackground: View {
    var body: some View {
        GeometryReader { geo in
            let s = DesignCanvas<EmptyView>.scale(for: geo.size)
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [Figma.safariTop, Figma.safariBottom], startPoint: .top, endPoint: .bottom)
                BackHill().fill(Figma.hillBack)
                    .frame(width: geo.size.width, height: 164 * s)
                    .offset(y: geo.size.height - 164 * s)
                FrontHill().fill(Figma.hillFront)
                    .frame(width: geo.size.width, height: 85 * s)
                    .offset(y: geo.size.height - 85 * s)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Listen & Match and Bubble Pop: plain cream.
struct CreamBackground: View {
    var body: some View {
        LinearGradient(colors: [Figma.creamTop, Figma.creamBottom], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Shapes

/// The band at the top of Tap the Letter.
struct BandShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 200))
        p.addCurve(to: CGPoint(x: 1400, y: 210), control1: CGPoint(x: 400, y: 60), control2: CGPoint(x: 866.7, y: 63.3))
        p.addLine(to: CGPoint(x: 1400, y: 0))
        p.addLine(to: CGPoint(x: 0, y: 0))
        p.closeSubpath()
        return stretch(p, from: CGSize(width: 1400, height: 210), to: rect)
    }
}

/// The two bunting strings.
struct BuntingString: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0.6, y: 35.8))
        p.addCurve(to: CGPoint(x: 450.6, y: 0.8), control1: CGPoint(x: 140.6, y: 135.8), control2: CGPoint(x: 290.6, y: 124.1))
        p.move(to: CGPoint(x: 880.6, y: 0.8))
        p.addCurve(to: CGPoint(x: 1400.6, y: 70.8), control1: CGPoint(x: 1033.9, y: 127.5), control2: CGPoint(x: 1207.3, y: 150.8))
        return stretch(p, from: CGSize(width: 1401, height: 118.2), to: rect)
    }
}

/// A bunting flag: a triangle pointing down.
struct FlagShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// The little eight-line sparkle between the flags.
struct SparkleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        for (a, b) in [((0.0, 13.0), (26.0, 13.0)), ((13, 0), (13, 26)), ((4, 4), (22, 22)), ((22, 4), (4, 22))] {
            p.move(to: CGPoint(x: a.0, y: a.1))
            p.addLine(to: CGPoint(x: b.0, y: b.1))
        }
        return stretch(p, from: CGSize(width: 26, height: 26), to: rect)
    }
}

/// The scalloped ground: a row of bumps, one every `period` points, as wide as the frame.
struct ScallopShape: Shape {
    var period: CGFloat

    func path(in rect: CGRect) -> Path {
        let base = rect.minY + rect.height * 19 / 90
        let lift = rect.height * 25.3 / 90
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: base))
        var x = rect.minX
        while x < rect.maxX {
            p.addCurve(to: CGPoint(x: x + period, y: base),
                       control1: CGPoint(x: x + period / 3, y: base - lift),
                       control2: CGPoint(x: x + period * 2 / 3, y: base - lift))
            x += period
        }
        p.addLine(to: CGPoint(x: x, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

struct BackHill: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 40.3))
        p.addCurve(to: CGPoint(x: 440, y: 44.3), control1: CGPoint(x: 160, y: -2.4), control2: CGPoint(x: 306.7, y: -1.1))
        p.addCurve(to: CGPoint(x: 850, y: 37.3), control1: CGPoint(x: 573.3, y: 89.6), control2: CGPoint(x: 710, y: 87.3))
        p.addCurve(to: CGPoint(x: 1366, y: 38.3), control1: CGPoint(x: 990, y: -12.7), control2: CGPoint(x: 1162, y: -12.4))
        p.addLine(to: CGPoint(x: 1366, y: 164.3))
        p.addLine(to: CGPoint(x: 0, y: 164.3))
        p.closeSubpath()
        return stretch(p, from: CGSize(width: 1366, height: 164.3), to: rect)
    }
}

struct FrontHill: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 20.8))
        p.addCurve(to: CGPoint(x: 690, y: 25.8), control1: CGPoint(x: 233.3, y: -8.5), control2: CGPoint(x: 463.3, y: -6.8))
        p.addCurve(to: CGPoint(x: 1366, y: 5.8), control1: CGPoint(x: 916.7, y: 58.5), control2: CGPoint(x: 1142, y: 51.8))
        p.addLine(to: CGPoint(x: 1366, y: 84.8))
        p.addLine(to: CGPoint(x: 0, y: 84.8))
        p.closeSubpath()
        return stretch(p, from: CGSize(width: 1366, height: 84.8), to: rect)
    }
}

// MARK: - Buttons

/// Figma's lilac pill buttons: Replay and Skip in the warm-up games.
struct LilacPillStyle: ButtonStyle {
    var height: CGFloat = 66
    var padding: CGFloat = 24

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Figma.text(27))
            .foregroundStyle(Figma.pillText)
            .padding(.horizontal, padding)
            .frame(minWidth: height, minHeight: height)
            .background(Capsule().fill(Figma.pillFace))
            .overlay(Capsule().strokeBorder(Figma.pillBorder, lineWidth: 2))
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
            .contentShape(Capsule())
    }
}

/// A Figma key: a flat face on a darker lip below it that sinks in when pressed (speakers, Next task, Back).
struct FigmaKeyStyle: ButtonStyle {
    var face: Color
    var lip: Color
    var border: Color = .clear
    var depth: CGFloat = 6
    var corner: CGFloat = 999
    var width: CGFloat
    var height: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        FigmaKeyBody(configuration: configuration, style: self)
    }
}

private struct FigmaKeyBody: View {
    let configuration: ButtonStyleConfiguration
    let style: FigmaKeyStyle
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: style.corner, style: .continuous)
        let pressed = configuration.isPressed
        configuration.label
            .frame(width: style.width, height: style.height)
            .background(shape.fill(isEnabled ? style.face : Figma.disabled))
            .overlay(shape.strokeBorder(style.border, lineWidth: 2))
            .offset(y: pressed ? style.depth * 0.7 : 0)
            .background(shape.fill(isEnabled ? style.lip : Figma.disabledLip).offset(y: style.depth))
            .padding(.bottom, style.depth)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .contentShape(shape)
    }
}

/// A tile that shrinks a little under the finger.
struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// White speaker glyph used on the Figma speakers.
struct SpeakerGlyph: View {
    var size: CGFloat

    var body: some View {
        Image(systemName: "speaker.wave.2.fill")
            .font(.system(size: size, weight: .bold))
            .foregroundStyle(.white)
    }
}

/// The gentle wobble of a wrong answer.
struct FigmaWobble: GeometryEffect {
    var travel: CGFloat = 10
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: travel * sin(animatableData * .pi * 4), y: 0))
    }
}

// MARK: - Warm-up controls (lilac)

struct LilacSkipButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) { Text("Skip"); Image(systemName: "chevron.right").font(.system(size: 20, weight: .heavy)) }
        }
        .buttonStyle(LilacPillStyle())
    }
}

// MARK: - Lesson controls (cream)

/// The back key at the top left of a lesson game.
struct CreamBackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left").font(.system(size: 22, weight: .bold)).foregroundStyle(Figma.keyIcon)
        }
        .buttonStyle(FigmaKeyStyle(face: .white, lip: Figma.keyLip, border: Figma.keyLine, depth: 6, corner: 19,
                                   width: 60, height: 61))
        .accessibilityLabel("Back")
    }
}

/// The lesson's steps (Story, Meet, Play, Write, as in LearningJourneyView) in Figma's cream colours: green and
/// ticked when done, yellow for now, on a track that fills up to now.
struct CreamStepTrail: View {
    let current: Int

    static let steps: [(title: String, icon: String)] = [("Story", "book"), ("Meet", "ear"),
                                                         ("Play", "puzzlepiece"), ("Write", "pencil")]
    private let gap: CGFloat = 150

    var body: some View {
        let last = Self.steps.count - 1
        ZStack(alignment: .topLeading) {
            Capsule().fill(Figma.creamTrack)
                .frame(width: gap * CGFloat(last), height: 8)
                .offset(x: 50, y: 25)
            Capsule().fill(Figma.okGreen)
                .frame(width: gap * CGFloat(min(max(current, 0), last)), height: 8)
                .offset(x: 50, y: 25)
            ForEach(Array(Self.steps.enumerated()), id: \.offset) { index, step in
                VStack(spacing: 8) {
                    circle(index, icon: step.icon)
                        .frame(height: 58)
                    Text(step.title)
                        .font(Figma.text(15))
                        .foregroundStyle(index == current ? Figma.creamInk : Figma.creamInk2)
                }
                .frame(width: 100)
                .offset(x: gap * CGFloat(index))
            }
        }
        .frame(width: gap * CGFloat(last) + 100, height: 86, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(current + 1) of \(Self.steps.count): \(Self.steps[min(current, last)].title)")
    }

    @ViewBuilder private func circle(_ index: Int, icon: String) -> some View {
        if index < current {
            Circle().fill(Figma.okGreen).frame(width: 46, height: 46)
                .background(Circle().fill(Figma.okGreenLip).offset(y: 4))
                .overlay(Image(systemName: "checkmark").font(.system(size: 19, weight: .heavy)).foregroundStyle(.white))
        } else if index == current {
            Circle().fill(Figma.nowFill).frame(width: 58, height: 58)
                .overlay(Circle().strokeBorder(Figma.starFill, lineWidth: 3))
                .background(Circle().fill(Figma.nowLip).offset(y: 4))
                .overlay(Image(systemName: icon).symbolVariant(.fill)
                    .font(.system(size: 24, weight: .bold)).foregroundStyle(Figma.starLine))
        } else {
            Circle().fill(Figma.creamSlot).frame(width: 46, height: 46)
                .overlay(Circle().strokeBorder(Figma.creamSlotLine, lineWidth: 3))
                .overlay(Image(systemName: icon).font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Figma.creamInk2))
        }
    }
}

/// The back key and the step trail at the top of a lesson game.
struct CreamLessonTopBar: View {
    let onBack: () -> Void

    var body: some View {
        CreamBackButton(action: onBack).place(30, 90)
        CreamStepTrail(current: 2)   // Play
            .frame(width: Figma.width)
            .place(0, 91)
    }
}

/// The green panel along the bottom after a right answer or a finished game, with Next task.
/// Drawn on the design canvas; its background runs past the canvas to the screen's edges.
struct CreamSuccessPanel: View {
    let title: String
    var subtitle: String = ""
    var button = "Next task"
    let action: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            Figma.okPanel
                .frame(width: Figma.width + 800, height: 146 + 200)
                .overlay(alignment: .top) { Figma.okPanelLine.frame(height: 3.5) }
                .offset(x: -400)
            Circle().fill(Figma.okGreen).frame(width: 80, height: 76)
                .overlay(Image(systemName: "checkmark").font(.system(size: 34, weight: .heavy)).foregroundStyle(.white))
                .place(92, 31)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(Figma.text(31))
                if !subtitle.isEmpty { Text(subtitle).font(Figma.text(18)) }
            }
            .foregroundStyle(Figma.okText)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: 700, height: 76, alignment: .leading)
            .place(198, 31)
            Button(action: action) {
                Text(button).font(Figma.text(22)).foregroundStyle(.white)
            }
            .buttonStyle(FigmaKeyStyle(face: Figma.okGreen, lip: Figma.okGreenDark, depth: 6, corner: 24,
                                       width: 344, height: 68))
            .place(932, 36)
        }
        .frame(width: Figma.width, height: 146, alignment: .topLeading)
        .place(0, 878)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

/// The note under a wrong answer.
struct NoLivesLostNote: View {
    var body: some View {
        Label("No lives lost. Every try helps you learn.", systemImage: "lightbulb")
            .font(Figma.rounded(18, .semibold))
            .foregroundStyle(Figma.creamInk2)
    }
}
