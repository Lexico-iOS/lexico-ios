// Mascot.swift
//
// The app's two mascots, a boy and a girl, drawn in flat 2D "cut-out" style and animated in code.
// There are no image files: each character is a puppet made of parts (hair, face, eyes, glasses,
// mouth, body, arms) and the parts move on their own:
//   • breathing and a gentle head sway, with the hair trailing slightly behind the head
//   • blinking, and eyes that glance between the path and the child
//   • a wave shortly after appearing and every 16 seconds, and a wave plus a little hop when tapped
// Reduce Motion (Settings › Accessibility) turns off the sway, the hop and the automatic waving.
// Blinking stays, and a tap still waves.
//
// Use:     Mascot(.boy)   or   Mascot(.girl)      then give it a height, e.g. .frame(height: 180)
// Drawing: everything is drawn in a 340 × 530 design box (MascotArt.box) and scaled to the view.

import SwiftUI

// MARK: - The view to use

struct Mascot: View {
    enum Kind { case boy, girl }

    let kind: Kind
    /// Stops the animation, e.g. while a full-screen story covers this screen.
    var isPaused: Bool

    init(_ kind: Kind, isPaused: Bool = false) {
        self.kind = kind
        self.isPaused = isPaused
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var tappedAt: Date?

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: isPaused)) { timeline in
            let now = timeline.date
            MascotFigure(kind: kind,
                         pose: MascotPose(time: now.timeIntervalSince(start),
                                          sinceTap: tappedAt.map { now.timeIntervalSince($0) },
                                          reduceMotion: reduceMotion))
        }
        .aspectRatio(MascotArt.box.width / MascotArt.box.height, contentMode: .fit)
        .contentShape(Rectangle())
        .onTapGesture { tappedAt = Date() }
    }
}

/// One still frame of a mascot in a given pose (used by `Mascot`, and handy for previews).
struct MascotFigure: View {
    let kind: Mascot.Kind
    var pose = MascotPose()

    var body: some View {
        Canvas { context, size in
            MascotArt.draw(kind, pose: pose, in: context, size: size)
        }
    }
}

// MARK: - Pose (what every moving part is doing at one moment)

struct MascotPose {
    var breath: CGFloat = 0        // 0 … 1, chest rises and the head lifts a little
    var hop: CGFloat = 0           // whole body up (negative) or down
    var hairLag: CGFloat = 0       // hair trails the head
    var headTilt: Double = 0       // degrees
    var eyeOpen: CGFloat = 1       // 0 closed … 1 open
    var look = CGPoint.zero        // where the pupils point
    var mouthOpen: CGFloat = 0     // 0 closed smile … 1 big open smile
    var browLift: CGFloat = 0      // eyebrows up
    var wave: CGFloat = 0          // 0 arm down … 1 arm up
    var waveSwing: Double = 0      // forearm swing while waving, degrees
}

extension MascotPose {
    static let waveLength: TimeInterval = 2.4
    static let autoWaveEvery: TimeInterval = 16

    /// The pose `time` seconds after the mascot appeared.
    init(time t: TimeInterval, sinceTap: TimeInterval?, reduceMotion: Bool) {
        self.init()

        if !reduceMotion {
            breath = Self.breathing(t)
            headTilt = sin(t * 2 * .pi / 7) * 2
            hairLag = (Self.breathing(t - 0.2) - breath) * 2
        }

        eyeOpen = Self.eyeOpenness(t)

        // Eyes look along the path (to the right) for a while, then back at the child.
        let p = max(0, t).truncatingRemainder(dividingBy: 7)
        let atChild = smoothStep(3.5, 3.8, p) - smoothStep(6.7, 7.0, p)
        look = CGPoint(x: 2.6 * (1 - atChild), y: -0.8 * (1 - atChild) + 0.6 * atChild)

        // Waving: whenever tapped and, unless Reduce Motion is on, shortly after appearing and every 16 s.
        var waveTime: TimeInterval?
        if let s = sinceTap, s >= 0, s < Self.waveLength {
            waveTime = s
        } else if !reduceMotion, t > 1.5 {
            let c = (t - 1.5).truncatingRemainder(dividingBy: Self.autoWaveEvery)
            if c < Self.waveLength { waveTime = c }
        }
        if let w = waveTime { applyWave(w) }

        // A little hop when tapped: crouch, jump, land. The hair catches up a moment later.
        if let s = sinceTap, !reduceMotion {
            hop = Self.hop(s)
            hairLag += (Self.hop(s - 0.07) - hop) * 0.7
        }
    }

    private mutating func applyWave(_ w: TimeInterval) {
        let up: CGFloat
        switch w {
        case ..<0.4: up = easeOutBack(w / 0.4)
        case ..<1.9: up = 1
        default: up = 1 - smoothStep(1.9, 2.4, w)
        }
        wave = up
        if w >= 0.4, w < 1.9 { waveSwing = sin((w - 0.4) / 1.5 * 3 * 2 * .pi) * 15 }

        let happy = min(1, max(0, up))
        mouthOpen = happy
        browLift = 3 * happy
        look = CGPoint(x: look.x * (1 - happy), y: look.y * (1 - happy))
    }

    static func breathing(_ t: TimeInterval) -> CGFloat {
        CGFloat((sin(t * 2 * .pi / 3.6) + 1) / 2)
    }

    static func hop(_ s: TimeInterval) -> CGFloat {
        switch s {
        case ..<0: return 0
        case ..<0.1: return 4 * CGFloat(sin(.pi * s / 0.1))
        case ..<0.55: return -22 * CGFloat(sin(.pi * (s - 0.1) / 0.45))
        default: return 0
        }
    }

    /// A blink every few seconds at slightly random moments, sometimes a double blink.
    static func eyeOpenness(_ t: TimeInterval) -> CGFloat {
        let period = 4.0
        let k = floor(t / period)
        let first = k * period + 0.6 + 2.4 * noise(k)
        var open = blink(t - first)
        if noise(k + 17) > 0.7 { open = min(open, blink(t - first - 0.32)) }
        return open
    }

    static func blink(_ x: TimeInterval) -> CGFloat {
        switch x {
        case ..<0: return 1
        case ..<0.07: return CGFloat(1 - x / 0.07)
        case ..<0.10: return 0
        case ..<0.17: return CGFloat((x - 0.10) / 0.07)
        default: return 1
        }
    }

    private static func noise(_ k: Double) -> Double {
        let v = sin(k * 12.9898) * 43758.5453
        return v - floor(v)
    }
}

private func smoothStep(_ a: Double, _ b: Double, _ x: Double) -> CGFloat {
    let t = min(1, max(0, (x - a) / (b - a)))
    return CGFloat(t * t * (3 - 2 * t))
}

private func easeOutBack(_ x: Double) -> CGFloat {
    let c1 = 1.70158, c3 = c1 + 1
    return CGFloat(1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2))
}

// MARK: - Shared drawing

enum MascotArt {
    /// Design box. The character stands in it with room above the hair for hopping;
    /// the bottom edge cuts the character at the thighs.
    static let box = CGSize(width: 340, height: 530)
    static let headroom: CGFloat = 30
    static let ink = rgb(0x2A1D17)
    static let line: CGFloat = 5

    static func draw(_ kind: Mascot.Kind, pose: MascotPose, in context: GraphicsContext, size: CGSize) {
        var ctx = context
        let k = min(size.width / box.width, size.height / box.height)
        ctx.translateBy(x: (size.width - box.width * k) / 2, y: size.height - box.height * k)
        ctx.scaleBy(x: k, y: k)
        ctx.clip(to: Path(CGRect(origin: .zero, size: box)))
        ctx.translateBy(x: 0, y: headroom + pose.hop)
        switch kind {
        case .boy: BoyArt.draw(ctx, pose)
        case .girl: GirlArt.draw(ctx, pose)
        }
    }

    // Face outline shared by both characters (forehead hidden under the hair).
    static let face: Path = {
        var p = Path()
        p.move(to: pt(78, 132))
        p.addCurve(to: pt(150, 254), control1: pt(70, 212), control2: pt(104, 254))
        p.addCurve(to: pt(222, 132), control1: pt(196, 254), control2: pt(230, 212))
        p.addCurve(to: pt(78, 132), control1: pt(214, 70), control2: pt(86, 70))
        p.closeSubpath()
        return p
    }()

    /// Face with a soft shadow cast by the hair in front of it.
    static func faceBase(_ head: GraphicsContext, skin: Color, shade: Color, hairShadow: Path, hairLag: CGFloat) {
        head.fill(face, with: .color(skin))
        var shadow = head
        shadow.clip(to: face)
        shadow.translateBy(x: 0, y: hairLag)
        shadow.fill(hairShadow, with: .color(shade))
        head.line(face, width: line)
    }

    static func blush(_ head: GraphicsContext, _ color: Color) {
        head.fill(Path(ellipseIn: CGRect(x: 90, y: 207, width: 28, height: 15)), with: .color(color))
        head.fill(Path(ellipseIn: CGRect(x: 182, y: 207, width: 28, height: 15)), with: .color(color))
    }

    static let eyeCentres = [pt(120, 186), pt(180, 186)]

    static func eyes(_ head: GraphicsContext, pose: MascotPose, radius: CGSize, iris: Color, lashes: Bool, outline: Bool = true) {
        for (i, c) in eyeCentres.enumerated() {
            let side: CGFloat = i == 0 ? -1 : 1
            let open = max(0, min(1, pose.eyeOpen))
            if open < 0.2 {
                // Closed: a soft downward arc.
                head.line(Path { p in
                    p.move(to: pt(c.x - radius.width, c.y + 1))
                    p.addQuadCurve(to: pt(c.x + radius.width, c.y + 1), control: pt(c.x, c.y + 9))
                }, width: 4.5)
                if lashes { lash(head, c, radius, side, closed: true) }
                continue
            }
            let ry = radius.height * open
            let white = Path(ellipseIn: CGRect(x: c.x - radius.width, y: c.y - ry, width: radius.width * 2, height: ry * 2))
            head.fill(white, with: .color(.white))
            var inside = head
            inside.clip(to: white)
            let ic = pt(c.x + pose.look.x, c.y + pose.look.y + 1)
            let ir = radius.width * 0.8
            inside.fill(Path(ellipseIn: CGRect(x: ic.x - ir, y: ic.y - ir, width: ir * 2, height: ir * 2)), with: .color(iris))
            let pr = ir * 0.58
            inside.fill(Path(ellipseIn: CGRect(x: ic.x - pr, y: ic.y - pr, width: pr * 2, height: pr * 2)), with: .color(rgb(0x1B120E)))
            inside.fill(Path(ellipseIn: CGRect(x: ic.x - 7, y: ic.y - 8, width: 7.5, height: 7.5)), with: .color(.white))
            inside.fill(Path(ellipseIn: CGRect(x: ic.x + 2.5, y: ic.y + 2.5, width: 3.6, height: 3.6)), with: .color(.white.opacity(0.9)))
            if outline { head.line(white, width: 3) }
            if lashes {
                // Upper lash line and two little lashes at the outer corner.
                head.line(Path { p in
                    p.move(to: pt(c.x - radius.width - 1, c.y - ry * 0.15))
                    p.addQuadCurve(to: pt(c.x + radius.width + 1, c.y - ry * 0.15), control: pt(c.x, c.y - ry * 1.42))
                }, width: 5)
                lash(head, c, radius, side, closed: false, ry: ry)
            }
        }
    }

    private static func lash(_ head: GraphicsContext, _ c: CGPoint, _ r: CGSize, _ side: CGFloat, closed: Bool, ry: CGFloat = 0) {
        let base = closed ? pt(c.x + side * r.width, c.y + 1) : pt(c.x + side * (r.width - 2), c.y - ry * 0.55)
        head.line(Path { p in
            p.move(to: base); p.addLine(to: pt(base.x + side * 7, base.y - 5))
            p.move(to: pt(base.x - side * 3, base.y - 3)); p.addLine(to: pt(base.x + side * 3, base.y - 9))
        }, width: 3)
    }

    static func brows(_ head: GraphicsContext, y: CGFloat, lift: CGFloat, color: Color, width: CGFloat) {
        let y = y - lift
        head.line(Path { p in
            p.move(to: pt(104, y + 3)); p.addQuadCurve(to: pt(132, y), control: pt(117, y - 7))
            p.move(to: pt(168, y)); p.addQuadCurve(to: pt(196, y + 3), control: pt(183, y - 7))
        }, color, width: width)
    }

    static func nose(_ head: GraphicsContext) {
        head.line(Path { p in
            p.move(to: pt(145, 208)); p.addQuadCurve(to: pt(155, 208), control: pt(151, 216))
        }, width: 3.5)
    }

    static func mouth(_ head: GraphicsContext, open m: CGFloat) {
        let m = max(0, min(1.15, m))
        if m < 0.08 {
            head.line(Path { p in
                p.move(to: pt(136, 227)); p.addQuadCurve(to: pt(164, 227), control: pt(150, 240))
            }, width: 4.5)
            return
        }
        let half = 14 + 4 * m
        var mouth = Path()
        mouth.move(to: pt(150 - half, 224))
        mouth.addQuadCurve(to: pt(150 + half, 224), control: pt(150, 230))
        mouth.addQuadCurve(to: pt(150 - half, 224), control: pt(150, 224 + 36 * m))
        mouth.closeSubpath()
        head.fill(mouth, with: .color(rgb(0x8E2A2E)))
        var inside = head
        inside.clip(to: mouth)
        inside.fill(Path(ellipseIn: CGRect(x: 138, y: 224 + 16 * m, width: 24, height: 22 * m)), with: .color(rgb(0xEE7171)))
        inside.fill(Path(CGRect(x: 130, y: 220, width: 40, height: 4 + 5 * m)), with: .color(.white))
        head.line(mouth, width: 4.5)
    }

    // MARK: Arms and hands

    struct ArmStyle {
        var sleeve: Color
        var cuff: Color?
        var shortSleeve = false
        var skin: Color
        var width: CGFloat
    }

    static func arm(_ ctx: GraphicsContext, _ s: CGPoint, _ e: CGPoint, _ w: CGPoint, _ style: ArmStyle,
                    openHand: Bool, thumbSide: CGFloat) {
        let dir = unit(w.x - e.x, w.y - e.y)
        if style.shortSleeve {
            ctx.limb(Path { p in p.move(to: s); p.addLine(to: e); p.addLine(to: w) }, style.skin, width: style.width)
            let end = pt(s.x + (e.x - s.x) * 0.42, s.y + (e.y - s.y) * 0.42)
            ctx.limb(Path { p in p.move(to: s); p.addLine(to: end) }, style.sleeve, width: style.width + 15)
        } else {
            let sleeveEnd = pt(w.x - dir.x * 2, w.y - dir.y * 2)
            ctx.limb(Path { p in p.move(to: s); p.addLine(to: e); p.addLine(to: sleeveEnd) }, style.sleeve, width: style.width)
            if let cuff = style.cuff {
                ctx.limb(Path { p in
                    p.move(to: pt(w.x - dir.x * 8, w.y - dir.y * 8)); p.addLine(to: pt(w.x - dir.x * 2, w.y - dir.y * 2))
                }, cuff, width: style.width - 2)
            }
        }
        hand(ctx, at: w, dir: dir, open: openHand, skin: style.skin, thumbSide: thumbSide)
    }

    static func hand(_ ctx: GraphicsContext, at w: CGPoint, dir: CGPoint, open: Bool, skin: Color, thumbSide: CGFloat) {
        var h = ctx
        h.translateBy(x: w.x + dir.x * 12, y: w.y + dir.y * 12)
        h.rotate(by: .radians(atan2(dir.x, -dir.y)))
        if open {
            h.shape(Path(ellipseIn: CGRect(x: thumbSide * 13 - 6, y: -5, width: 12, height: 17)), skin)
            h.shape(Path(roundedRect: CGRect(x: -13, y: -17, width: 26, height: 30), cornerRadius: 12), skin)
            h.line(Path { p in
                p.move(to: pt(-4.5, -17)); p.addLine(to: pt(-4.5, -9))
                p.move(to: pt(4.5, -17)); p.addLine(to: pt(4.5, -9))
            }, width: 2.5)
        } else {
            h.shape(Path(ellipseIn: CGRect(x: -13, y: -13, width: 26, height: 26)), skin)
            h.line(Path { p in p.move(to: pt(-6, -5)); p.addQuadCurve(to: pt(6, -5), control: pt(0, 0)) }, width: 2.5)
        }
    }

    /// Point at the end of a limb segment: `angle` is measured from straight down, `side` +1 swings to the right.
    static func reach(_ from: CGPoint, length: CGFloat, angle: Double, side: CGFloat) -> CGPoint {
        let a = angle * .pi / 180
        return pt(from.x + side * length * CGFloat(sin(a)), from.y + length * CGFloat(cos(a)))
    }
}

// MARK: - The boy: tousled brown hair, round glasses, white hoodie, blue jacket, school bag

enum BoyArt {
    static let skin = rgb(0xF4C7A1), skinShade = rgb(0xE3A57F), blush = rgb(0xF48C7F, 0.45)
    static let hair = rgb(0x7B4A2B), hairShade = rgb(0x5A341E), hairShine = rgb(0xA26B45)
    static let iris = rgb(0x5A3720), frame = rgb(0x27375A)
    static let jacket = rgb(0x3D72D6), jacketShade = rgb(0x2D58AE)
    static let hoodie = rgb(0xFBF8F2), hoodieShade = rgb(0xE3DACB)
    static let strap = rgb(0xF2A93B), strapShade = rgb(0xD48A22), metal = rgb(0xC7CCD6)

    static func draw(_ ctx: GraphicsContext, _ pose: MascotPose) {
        let upper = ctx.moved(0, -pose.breath * 3)
        let head = upper.turned(pose.headTilt, around: pt(150, 255))
        let hairCtx = head.moved(0, pose.hairLag)
        let body = ctx.scaled(1 + pose.breath * 0.006, 1 + pose.breath * 0.011, around: pt(150, 560))

        // Hair behind the head
        hairCtx.shape(backHair, hair)
        let hairInside = hairCtx.clipped(backHair)
        hairInside.line(Path { p in
            p.move(to: pt(96, 54)); p.addQuadCurve(to: pt(134, 38), control: pt(110, 38))
        }, hairShine, width: 7)
        hairInside.line(Path { p in
            p.move(to: pt(70, 96)); p.addQuadCurve(to: pt(84, 128), control: pt(70, 116))
            p.move(to: pt(150, 44)); p.addQuadCurve(to: pt(158, 84), control: pt(148, 66))
            p.move(to: pt(208, 52)); p.addQuadCurve(to: pt(198, 88), control: pt(210, 72))
            p.move(to: pt(240, 104)); p.addQuadCurve(to: pt(226, 132), control: pt(240, 122))
        }, hairShade, width: 3.5)

        torso(body)

        // Neck, tucked into the hood
        upper.shape(Path(roundedRect: CGRect(x: 136, y: 228, width: 28, height: 52), cornerRadius: 8), skin)
        upper.clipped(Path(CGRect(x: 136, y: 228, width: 28, height: 52)))
            .fill(Path(ellipseIn: CGRect(x: 128, y: 236, width: 44, height: 22)), with: .color(skinShade))
        collarFront(body)

        // Ears
        for x in [CGFloat(72), 228] {
            head.shape(Path(ellipseIn: CGRect(x: x - 13, y: 174, width: 26, height: 36)), skin)
            head.line(Path { p in
                p.move(to: pt(x, 184)); p.addQuadCurve(to: pt(x, 200), control: pt(x + (x < 150 ? -6 : 6), 192))
            }, skinShade, width: 3.5)
        }

        MascotArt.faceBase(head, skin: skin, shade: skinShade,
                           hairShadow: fringeFill.offsetBy(dx: 3, dy: 9), hairLag: pose.hairLag)

        // Fringe over the forehead (only its lower edge is outlined, so it merges with the hair behind)
        hairCtx.fill(fringeFill, with: .color(hair))
        hairCtx.line(fringeEdge, width: MascotArt.line)
        hairCtx.clipped(fringeFill).line(Path { p in
            p.move(to: pt(112, 98)); p.addQuadCurve(to: pt(122, 126), control: pt(112, 114))
            p.move(to: pt(162, 94)); p.addQuadCurve(to: pt(170, 124), control: pt(162, 110))
        }, hairShade, width: 3.5)

        MascotArt.blush(head, blush)
        MascotArt.eyes(head, pose: pose, radius: CGSize(width: 15, height: 18), iris: iris, lashes: false, outline: false)
        glasses(head)
        MascotArt.brows(head, y: 147, lift: pose.browLift, color: hairShade, width: 6.5)
        MascotArt.nose(head)
        MascotArt.mouth(head, open: pose.mouthOpen)

        arms(upper, pose)
    }

    static let backHair: Path = {
        var p = Path()
        p.move(to: pt(68, 190))
        p.addQuadCurve(to: pt(52, 150), control: pt(54, 176))
        p.addQuadCurve(to: pt(38, 116), control: pt(38, 140))
        p.addQuadCurve(to: pt(58, 98), control: pt(42, 104))
        p.addQuadCurve(to: pt(46, 64), control: pt(42, 84))
        p.addQuadCurve(to: pt(84, 58), control: pt(60, 54))
        p.addQuadCurve(to: pt(88, 24), control: pt(78, 38))
        p.addQuadCurve(to: pt(124, 34), control: pt(104, 20))
        p.addQuadCurve(to: pt(152, 6), control: pt(130, 12))
        p.addQuadCurve(to: pt(172, 32), control: pt(168, 12))
        p.addQuadCurve(to: pt(212, 20), control: pt(190, 16))
        p.addQuadCurve(to: pt(222, 52), control: pt(222, 32))
        p.addQuadCurve(to: pt(258, 58), control: pt(244, 44))
        p.addQuadCurve(to: pt(248, 92), control: pt(260, 76))
        p.addQuadCurve(to: pt(266, 118), control: pt(264, 100))
        p.addQuadCurve(to: pt(248, 146), control: pt(260, 136))
        p.addQuadCurve(to: pt(232, 190), control: pt(246, 176))
        p.closeSubpath()
        return p
    }()

    /// Lower edge of the fringe: tousled locks swept to the right, with sideburns at both ends.
    static let fringeEdge: Path = {
        var p = Path()
        p.move(to: pt(80, 178))
        p.addQuadCurve(to: pt(82, 126), control: pt(72, 150))
        p.addQuadCurve(to: pt(102, 140), control: pt(92, 128))
        p.addQuadCurve(to: pt(110, 112), control: pt(104, 124))
        p.addQuadCurve(to: pt(136, 136), control: pt(126, 116))
        p.addQuadCurve(to: pt(144, 108), control: pt(140, 120))
        p.addQuadCurve(to: pt(170, 134), control: pt(162, 112))
        p.addQuadCurve(to: pt(178, 108), control: pt(174, 118))
        p.addQuadCurve(to: pt(204, 132), control: pt(196, 110))
        p.addQuadCurve(to: pt(210, 114), control: pt(208, 120))
        p.addQuadCurve(to: pt(224, 148), control: pt(224, 126))
        p.addQuadCurve(to: pt(220, 178), control: pt(228, 164))
        return p
    }()

    static let fringeFill: Path = {
        var p = fringeEdge
        p.addLine(to: pt(238, 150))
        p.addLine(to: pt(238, 80))
        p.addLine(to: pt(62, 80))
        p.addLine(to: pt(62, 150))
        p.closeSubpath()
        return p
    }()

    static func glasses(_ head: GraphicsContext) {
        var frames = Path()
        for c in MascotArt.eyeCentres {
            frames.addEllipse(in: CGRect(x: c.x - 27, y: c.y - 27, width: 54, height: 54))
        }
        frames.move(to: pt(147, 184)); frames.addQuadCurve(to: pt(153, 184), control: pt(150, 179))
        frames.move(to: pt(93, 182)); frames.addLine(to: pt(80, 178))
        frames.move(to: pt(207, 182)); frames.addLine(to: pt(220, 178))
        for c in MascotArt.eyeCentres {
            head.fill(Path(ellipseIn: CGRect(x: c.x - 27, y: c.y - 27, width: 54, height: 54)), with: .color(.white.opacity(0.12)))
        }
        head.line(frames, width: 9)
        head.line(frames, frame, width: 5)
        head.line(Path { p in
            for c in MascotArt.eyeCentres {
                p.move(to: pt(c.x + 10, c.y - 17)); p.addQuadCurve(to: pt(c.x + 18, c.y - 7), control: pt(c.x + 17, c.y - 15))
            }
        }, .white.opacity(0.75), width: 3)
    }

    static func torso(_ body: GraphicsContext) {
        // Jacket
        var jacketPath = Path()
        jacketPath.move(to: pt(104, 262))
        jacketPath.addCurve(to: pt(60, 312), control1: pt(84, 266), control2: pt(62, 282))
        jacketPath.addLine(to: pt(52, 560))
        jacketPath.addLine(to: pt(248, 560))
        jacketPath.addLine(to: pt(240, 312))
        jacketPath.addCurve(to: pt(196, 262), control1: pt(238, 282), control2: pt(216, 266))
        jacketPath.closeSubpath()
        body.fill(jacketPath, with: .color(jacket))
        let shade = body.clipped(jacketPath)
        shade.fill(Path { p in
            p.move(to: pt(60, 300)); p.addLine(to: pt(82, 318)); p.addLine(to: pt(76, 560)); p.addLine(to: pt(40, 560)); p.closeSubpath()
            p.move(to: pt(240, 300)); p.addLine(to: pt(218, 318)); p.addLine(to: pt(224, 560)); p.addLine(to: pt(260, 560)); p.closeSubpath()
        }, with: .color(jacketShade))
        body.line(jacketPath, width: MascotArt.line)

        // Hood behind the neck
        var hood = Path()
        hood.move(to: pt(94, 278))
        hood.addCurve(to: pt(206, 278), control1: pt(112, 250), control2: pt(188, 250))
        hood.addCurve(to: pt(150, 308), control1: pt(200, 298), control2: pt(176, 308))
        hood.addCurve(to: pt(94, 278), control1: pt(124, 308), control2: pt(100, 298))
        hood.closeSubpath()

        // Hoodie front, seen between the open jacket
        var front = Path()
        front.move(to: pt(116, 270))
        front.addCurve(to: pt(110, 560), control1: pt(110, 340), control2: pt(108, 440))
        front.addLine(to: pt(190, 560))
        front.addCurve(to: pt(184, 270), control1: pt(192, 440), control2: pt(190, 340))
        front.closeSubpath()
        body.fill(front, with: .color(hoodie))
        body.clipped(front).fill(Path(ellipseIn: CGRect(x: 112, y: 286, width: 76, height: 34)), with: .color(hoodieShade))
        body.line(front, width: MascotArt.line)
        body.line(Path { p in
            p.move(to: pt(118, 452)); p.addLine(to: pt(128, 414)); p.addLine(to: pt(172, 414)); p.addLine(to: pt(182, 452))
        }, width: 3.5)

        body.shape(hood, hoodie)
        body.clipped(hood).fill(Path(ellipseIn: CGRect(x: 112, y: 262, width: 76, height: 26)), with: .color(hoodieShade))

        // School bag straps
        for flip in [false, true] {
            let x: (CGFloat) -> CGFloat = { flip ? 300 - $0 : $0 }
            var s = Path()
            s.move(to: pt(x(80), 280)); s.addLine(to: pt(x(98), 280))
            s.addQuadCurve(to: pt(x(96), 390), control: pt(x(100), 330))
            s.addQuadCurve(to: pt(x(74), 462), control: pt(x(94), 440))
            s.addLine(to: pt(x(58), 452))
            s.addQuadCurve(to: pt(x(78), 384), control: pt(x(76), 430))
            s.addQuadCurve(to: pt(x(80), 280), control: pt(x(76), 330))
            s.closeSubpath()
            body.shape(s, strap)
            body.clipped(s).fill(Path(CGRect(x: x(flip ? 92 : 80) - (flip ? 6 : 0), y: 280, width: 6, height: 190)), with: .color(strapShade))
            body.shape(Path(roundedRect: CGRect(x: x(flip ? 98 : 77) , y: 352, width: 21, height: 13), cornerRadius: 3), metal, line: 3.5)
        }
    }

    static func collarFront(_ body: GraphicsContext) {
        var neckline = Path()
        neckline.move(to: pt(130, 272))
        neckline.addQuadCurve(to: pt(170, 272), control: pt(150, 292))
        neckline.addLine(to: pt(172, 300))
        neckline.addLine(to: pt(128, 300))
        neckline.closeSubpath()
        body.fill(neckline, with: .color(hoodie))
        body.line(Path { p in p.move(to: pt(130, 272)); p.addQuadCurve(to: pt(170, 272), control: pt(150, 292)) }, width: MascotArt.line)

        // Drawstrings
        let strings = Path { p in
            p.move(to: pt(140, 288)); p.addQuadCurve(to: pt(136, 342), control: pt(140, 318))
            p.move(to: pt(160, 288)); p.addQuadCurve(to: pt(164, 342), control: pt(160, 318))
        }
        body.line(strings, width: 7)
        body.line(strings, hoodie, width: 3)
        for x in [CGFloat(136), 164] {
            body.shape(Path(roundedRect: CGRect(x: x - 3.5, y: 338, width: 7, height: 12), cornerRadius: 3), metal, line: 3)
        }
    }

    static func arms(_ upper: GraphicsContext, _ pose: MascotPose) {
        let style = MascotArt.ArmStyle(sleeve: jacket, cuff: hoodie, skin: skin, width: 31)

        // Left hand holds the bag strap.
        MascotArt.arm(upper, pt(78, 306), pt(56, 380), pt(84, 396), style, openHand: false, thumbSide: 1)

        // Right hand holds the other strap, and lets go to wave.
        let w = Double(pose.wave)
        let shoulder = pt(222, 306)
        let elbow = MascotArt.reach(shoulder, length: 77, angle: 16.6 + (135 - 16.6) * w, side: 1)
        let wrist = MascotArt.reach(elbow, length: 32 + (66 - 32) * CGFloat(w),
                                    angle: -60.3 + (168 + pose.waveSwing + 60.3) * w, side: 1)
        MascotArt.arm(upper, shoulder, elbow, wrist, style, openHand: w > 0.35, thumbSide: -1)
    }
}

// MARK: - The girl: bob with curtain bangs and a yellow hairband, teal pinafore over a yellow T-shirt

enum GirlArt {
    static let skin = rgb(0xC98A5C), skinShade = rgb(0xAC6C44), blush = rgb(0xE8705F, 0.42)
    static let hair = rgb(0x2E1D18), hairShade = rgb(0x1A100C), hairShine = rgb(0x55392E)
    static let iris = rgb(0x4A2A1A)
    static let band = rgb(0xFFC83D)
    static let shirt = rgb(0xFFD45C)
    static let dress = rgb(0x1FA595), dressShade = rgb(0x178577)
    static let petal = rgb(0xFF7A8C), petalMiddle = rgb(0xFFB13B)
    static let pencil = rgb(0xFFC83D), wood = rgb(0xF6D6A8)

    static func draw(_ ctx: GraphicsContext, _ pose: MascotPose) {
        let upper = ctx.moved(0, -pose.breath * 3)
        let head = upper.turned(pose.headTilt, around: pt(150, 255))
        let hairCtx = head.moved(0, pose.hairLag)
        let body = ctx.scaled(1 + pose.breath * 0.006, 1 + pose.breath * 0.011, around: pt(150, 560))

        // Hair behind the head, down to the shoulders
        hairCtx.shape(backHair, hair)
        let hairInside = hairCtx.clipped(backHair)
        hairInside.fill(Path(ellipseIn: CGRect(x: 80, y: 214, width: 140, height: 60)), with: .color(hairShade))
        hairInside.line(Path { p in
            p.move(to: pt(68, 112)); p.addQuadCurve(to: pt(70, 222), control: pt(60, 170))
            p.move(to: pt(232, 112)); p.addQuadCurve(to: pt(230, 222), control: pt(240, 170))
        }, hairShade, width: 3.5)

        torso(body)

        upper.shape(Path(roundedRect: CGRect(x: 137, y: 228, width: 26, height: 56), cornerRadius: 8), skin)
        upper.clipped(Path(CGRect(x: 137, y: 228, width: 26, height: 56)))
            .fill(Path(ellipseIn: CGRect(x: 128, y: 236, width: 44, height: 22)), with: .color(skinShade))
        neckline(body)

        MascotArt.faceBase(head, skin: skin, shade: skinShade,
                           hairShadow: frontFill.offsetBy(dx: 0, dy: 8), hairLag: pose.hairLag)

        // Curtain bangs and side locks
        hairCtx.fill(frontFill, with: .color(hair))
        hairCtx.line(frontEdge, width: MascotArt.line)
        let inFront = hairCtx.clipped(frontFill)
        inFront.line(Path { p in
            p.move(to: pt(140, 96)); p.addQuadCurve(to: pt(112, 132), control: pt(122, 106))
            p.move(to: pt(160, 96)); p.addQuadCurve(to: pt(188, 132), control: pt(178, 106))
        }, hairShade, width: 3.5)
        hairCtx.clipped(backHair).line(Path { p in
            p.move(to: pt(84, 72)); p.addQuadCurve(to: pt(120, 46), control: pt(96, 52))
        }, hairShine, width: 7)

        hairband(hairCtx)

        MascotArt.blush(head, blush)
        MascotArt.eyes(head, pose: pose, radius: CGSize(width: 16, height: 19), iris: iris, lashes: true)
        MascotArt.brows(head, y: 154, lift: pose.browLift, color: hair, width: 4.5)
        MascotArt.nose(head)
        MascotArt.mouth(head, open: pose.mouthOpen)

        arms(upper, pose)
    }

    static let backHair: Path = {
        var p = Path()
        p.move(to: pt(150, 32))
        p.addCurve(to: pt(56, 146), control1: pt(90, 32), control2: pt(56, 84))
        p.addCurve(to: pt(60, 234), control1: pt(56, 190), control2: pt(54, 214))
        p.addQuadCurve(to: pt(100, 252), control: pt(66, 258))
        p.addLine(to: pt(200, 252))
        p.addQuadCurve(to: pt(240, 234), control: pt(234, 258))
        p.addCurve(to: pt(244, 146), control1: pt(246, 214), control2: pt(244, 190))
        p.addCurve(to: pt(150, 32), control1: pt(244, 84), control2: pt(210, 32))
        p.closeSubpath()
        return p
    }()

    /// Inner edges of the side locks and the curtain bangs (the outer edges merge with the hair behind).
    static let frontEdge: Path = {
        var p = Path()
        p.move(to: pt(62, 236))
        p.addQuadCurve(to: pt(96, 244), control: pt(76, 254))
        p.addCurve(to: pt(84, 150), control1: pt(94, 212), control2: pt(84, 178))
        p.addQuadCurve(to: pt(150, 102), control: pt(124, 148))
        p.addQuadCurve(to: pt(216, 150), control: pt(176, 148))
        p.addCurve(to: pt(204, 244), control1: pt(216, 178), control2: pt(206, 212))
        p.addQuadCurve(to: pt(238, 236), control: pt(224, 254))
        return p
    }()

    static let frontFill: Path = {
        var p = frontEdge
        p.addLine(to: pt(240, 150))
        p.addLine(to: pt(220, 92))
        p.addLine(to: pt(80, 92))
        p.addLine(to: pt(60, 150))
        p.closeSubpath()
        return p
    }()

    static func hairband(_ hairCtx: GraphicsContext) {
        hairCtx.limb(Path { p in
            p.move(to: pt(68, 128)); p.addQuadCurve(to: pt(232, 128), control: pt(150, 22))
        }, band, width: 13)
        // A little flower on the band
        let c = pt(196, 90)
        for i in 0..<5 {
            let a = Double(i) / 5 * 2 * .pi - .pi / 2
            let p = pt(c.x + 9 * CGFloat(cos(a)), c.y + 9 * CGFloat(sin(a)))
            hairCtx.shape(Path(ellipseIn: CGRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)), petal, line: 3)
        }
        hairCtx.shape(Path(ellipseIn: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12)), petalMiddle, line: 3)
    }

    static func torso(_ body: GraphicsContext) {
        var shirtPath = Path()
        shirtPath.move(to: pt(108, 264))
        shirtPath.addCurve(to: pt(66, 312), control1: pt(88, 268), control2: pt(68, 284))
        shirtPath.addLine(to: pt(64, 440))
        shirtPath.addLine(to: pt(236, 440))
        shirtPath.addLine(to: pt(234, 312))
        shirtPath.addCurve(to: pt(192, 264), control1: pt(232, 284), control2: pt(212, 268))
        shirtPath.closeSubpath()
        body.shape(shirtPath, shirt)

        // Pinafore: bib, skirt, straps and buttons
        var dressPath = Path()
        dressPath.move(to: pt(112, 324))
        dressPath.addLine(to: pt(188, 324))
        dressPath.addLine(to: pt(192, 420))
        dressPath.addLine(to: pt(232, 420))
        dressPath.addQuadCurve(to: pt(270, 560), control: pt(256, 480))
        dressPath.addLine(to: pt(30, 560))
        dressPath.addQuadCurve(to: pt(68, 420), control: pt(44, 480))
        dressPath.addLine(to: pt(108, 420))
        dressPath.closeSubpath()
        body.fill(dressPath, with: .color(dress))
        body.clipped(dressPath).fill(Path { p in
            p.move(to: pt(232, 420)); p.addQuadCurve(to: pt(270, 560), control: pt(256, 480)); p.addLine(to: pt(224, 560)); p.addLine(to: pt(206, 420)); p.closeSubpath()
        }, with: .color(dressShade))
        body.line(dressPath, width: MascotArt.line)
        body.line(Path { p in p.move(to: pt(108, 420)); p.addLine(to: pt(192, 420)) }, width: 3.5)
        body.limb(Path { p in
            p.move(to: pt(118, 326)); p.addLine(to: pt(108, 280))
            p.move(to: pt(182, 326)); p.addLine(to: pt(192, 280))
        }, dress, width: 12)
        for x in [CGFloat(118), 182] {
            body.shape(Path(ellipseIn: CGRect(x: x - 6.5, y: 326, width: 13, height: 13)), band, line: 3)
        }

        // Pencil peeking out of the bib pocket
        let tilted = body.turned(10, around: pt(160, 356))
        tilted.shape(Path(CGRect(x: 154, y: 312, width: 13, height: 44)), pencil, line: 3.5)
        tilted.shape(Path { p in
            p.move(to: pt(154, 312)); p.addLine(to: pt(160.5, 296)); p.addLine(to: pt(167, 312)); p.closeSubpath()
        }, wood, line: 3.5)
        tilted.fill(Path { p in
            p.move(to: pt(158, 301)); p.addLine(to: pt(160.5, 295)); p.addLine(to: pt(163, 301)); p.closeSubpath()
        }, with: .color(MascotArt.ink))
        body.shape(Path(roundedRect: CGRect(x: 124, y: 352, width: 52, height: 38), cornerRadius: 9), dressShade, line: 4)
    }

    static func neckline(_ body: GraphicsContext) {
        var n = Path()
        n.move(to: pt(128, 270))
        n.addQuadCurve(to: pt(172, 270), control: pt(150, 292))
        n.addLine(to: pt(174, 300))
        n.addLine(to: pt(126, 300))
        n.closeSubpath()
        body.fill(n, with: .color(shirt))
        body.line(Path { p in p.move(to: pt(128, 270)); p.addQuadCurve(to: pt(172, 270), control: pt(150, 292)) }, width: MascotArt.line)
    }

    static func arms(_ upper: GraphicsContext, _ pose: MascotPose) {
        let style = MascotArt.ArmStyle(sleeve: shirt, cuff: nil, shortSleeve: true, skin: skin, width: 23)

        // Left hand rests in front; right hand joins it, and lets go to wave.
        MascotArt.arm(upper, pt(82, 306), pt(68, 374), pt(134, 404), style, openHand: false, thumbSide: 1)

        let w = Double(pose.wave)
        let shoulder = pt(218, 306)
        let elbow = MascotArt.reach(shoulder, length: 69, angle: 11.6 + (135 - 11.6) * w, side: 1)
        let wrist = MascotArt.reach(elbow, length: 72 + (62 - 72) * CGFloat(w),
                                    angle: -65.6 + (168 + pose.waveSwing + 65.6) * w, side: 1)
        MascotArt.arm(upper, shoulder, elbow, wrist, style, openHand: w > 0.35, thumbSide: -1)
    }
}

// MARK: - Small helpers

private func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

private func unit(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
    let l = max(0.0001, (x * x + y * y).squareRoot())
    return CGPoint(x: x / l, y: y / l)
}

private func rgb(_ hex: UInt32, _ alpha: Double = 1) -> Color {
    Color(.sRGB,
          red: Double((hex >> 16) & 0xFF) / 255,
          green: Double((hex >> 8) & 0xFF) / 255,
          blue: Double(hex & 0xFF) / 255,
          opacity: alpha)
}

private extension GraphicsContext {
    /// Fill a shape and outline it in ink.
    func shape(_ path: Path, _ color: Color, line: CGFloat = MascotArt.line) {
        fill(path, with: .color(color))
        stroke(path, with: .color(MascotArt.ink), style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
    }

    func line(_ path: Path, _ color: Color = MascotArt.ink, width: CGFloat) {
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    /// A thick rounded stroke with an ink outline (arms, sleeves, straps, hairband).
    func limb(_ path: Path, _ color: Color, width: CGFloat) {
        line(path, width: width + MascotArt.line * 1.6)
        line(path, color, width: width)
    }

    func moved(_ dx: CGFloat, _ dy: CGFloat) -> GraphicsContext {
        var c = self
        c.translateBy(x: dx, y: dy)
        return c
    }

    func turned(_ degrees: Double, around p: CGPoint) -> GraphicsContext {
        var c = self
        c.translateBy(x: p.x, y: p.y)
        c.rotate(by: .degrees(degrees))
        c.translateBy(x: -p.x, y: -p.y)
        return c
    }

    func scaled(_ sx: CGFloat, _ sy: CGFloat, around p: CGPoint) -> GraphicsContext {
        var c = self
        c.translateBy(x: p.x, y: p.y)
        c.scaleBy(x: sx, y: sy)
        c.translateBy(x: -p.x, y: -p.y)
        return c
    }

    func clipped(_ path: Path) -> GraphicsContext {
        var c = self
        c.clip(to: path)
        return c
    }
}

#Preview("Mascots") {
    HStack(spacing: 40) {
        Mascot(.boy).frame(height: 360)
        Mascot(.girl).frame(height: 360)
    }
    .padding(40)
    .background(Color(red: 0.92, green: 0.95, blue: 0.87))
}
