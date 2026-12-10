// 14 · Writing Pad
// Figma: Frame 25 (page "version 2"), redesigned as a free writing page for kids.
//
// A free page that comes after each letter: the child can write anything.
// • A spiral-bound notebook page fills the screen, with handwriting lines (solid top line,
//   dashed middle, solid baseline) and a few doodles in the corners.
// • A "pencil case" tray holds the only tools: a big Pencil, a pink Eraser, and three thickness
//   blobs. Pencil and eraser each remember their own thickness.
//   Undo ("Oops") is there too.
// • Many pages, like a real notepad: every page keeps its writing. A folded corner at the bottom
//   right ("New page" / "Next") invites the child to turn the page; the page lifts up over the
//   spiral rings with a smooth flip. "Page 2 / 3" with arrows lets them look back.
// • The boy says hello; "Done!" celebrates the child's writing with stars (no checking — there
//   is no right answer on a free page).
// • The tray sits on the left in landscape (away from a right hand) and along the bottom in
//   portrait. Apple Pencil: with "Only Draw with Apple Pencil" on, a resting hand leaves no
//   marks. On the simulator the mouse can draw.

import PencilKit
import SwiftUI

struct WritingPadView: View {
    /// A letter to practise (the D lesson uses "D"): each row starts with a faint grey model to
    /// copy. Nil = a free page.
    var guideLetter: Character? = nil
    /// Called after "Done!" (used by the learning journey).
    var onFinish: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var pad = WritingPad()
    @State private var speech = SpeechService.shared
    @State private var celebrate = 0
    @State private var bubbleShown = true
    /// The page that is turning (a picture of it), and how far it has turned (0 = flat, 1 = gone).
    @State private var flip: FlipSheet?
    @State private var flipProgress = 0.0
    @State private var showIntro = false

    private static let praise = ["Great writing!", "Wow, super job!", "That looks amazing!", "You're a star writer!"]

    var body: some View {
        GeometryReader { geo in
            let portrait = geo.size.height > geo.size.width
            let s = portrait ? min(geo.size.width / 1024, geo.size.height / 1366)
                             : min(geo.size.width / 1366, geo.size.height / 1024)
            ZStack {
                KidsBackground()

                VStack(spacing: 14 * s) {
                    header(s)
                    if portrait {
                        VStack(spacing: 16 * s) {
                            notebook(s).introTarget()
                            tray(s, vertical: false)
                        }
                    } else {
                        HStack(spacing: 18 * s) {
                            tray(s, vertical: true)
                            notebook(s).introTarget()
                        }
                    }
                }
                .padding(.horizontal, 24 * s)
                .padding(.top, 10 * s)
                .padding(.bottom, 20 * s)

                if celebrate > 0 {
                    StarBurst(trigger: celebrate)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.selection, trigger: pad.tool)
        .sensoryFeedback(.selection, trigger: pad.size)
        .sensoryFeedback(.success, trigger: celebrate)
        .onChange(of: pad.isEmpty) { _, empty in
            if !empty { withAnimation(.spring(duration: 0.4)) { bubbleShown = false } }
        }
        .task {
            speech.prefetch(lines: ["Let's write! You can write anything you like."] + Self.praise)
            if guideLetter != nil {
                bubbleShown = false
                showIntro = true          // the intro explains the D page
                return
            }
            try? await Task.sleep(for: .seconds(0.5))
            speech.say("Let's write! You can write anything you like.")
        }
        .activityIntro($showIntro,
                       message: "Write \(String(guideLetter ?? "D")) on the lines!",
                       voice: "Now write the letter \(String(guideLetter ?? "D")). Copy the grey letters on each line, then tap Done!",
                       icon: "pencil.tip") {}
        .onDisappear { speech.stop() }
    }

    // MARK: - Header

    private func header(_ s: CGFloat) -> some View {
        HStack(spacing: 16 * s) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: TextSize.scaled(24 * s), weight: .heavy))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 64 * s, height: 64 * s)
                    .background(Circle().fill(.white))
                    .shadow(color: .black.opacity(0.08), radius: 6 * s, y: 3 * s)
            }
            .buttonStyle(Bouncy())
            .accessibilityLabel("Back")

            VStack(alignment: .leading, spacing: 0) {
                Text("PRACTICE")
                    .font(.system(size: TextSize.scaled(14 * s), weight: .heavy, design: .rounded))
                    .tracking(1.2 * s)
                    .foregroundStyle(Palette.label)
                Text(guideLetter.map { "Write \(String($0))" } ?? "Writing pad")
                    .font(.system(size: TextSize.scaled(32 * s), weight: .heavy, design: .rounded))
                    .foregroundStyle(Palette.ink)
            }
            .fixedSize()

            Spacer(minLength: 8 * s)

            // The boy cheers the child on; his bubble hides once writing starts.
            HStack(spacing: 6 * s) {
                if bubbleShown {
                    Text("Write anything you like!")
                        .font(.system(size: TextSize.scaled(20 * s), weight: .bold, design: .rounded))
                        .foregroundStyle(Palette.ink)
                        .padding(.horizontal, 18 * s)
                        .padding(.vertical, 12 * s)
                        .background(Capsule().fill(.white))
                        .shadow(color: .black.opacity(0.06), radius: 6 * s, y: 3 * s)
                        .transition(.scale(scale: 0.6, anchor: .trailing).combined(with: .opacity))
                }
                Image("BoyMascot")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 96 * s)
                    .keyframeAnimator(initialValue: 0.0, trigger: celebrate) { content, lift in
                        content.offset(y: lift)
                    } keyframes: { _ in
                        KeyframeTrack {
                            CubicKeyframe(-26, duration: 0.18)
                            CubicKeyframe(0, duration: 0.18)
                            CubicKeyframe(-10, duration: 0.12)
                            CubicKeyframe(0, duration: 0.12)
                        }
                    }
                    .accessibilityHidden(true)
            }

            Button(action: done) {
                HStack(spacing: 8 * s) {
                    Image(systemName: "star.fill")
                        .font(.system(size: TextSize.scaled(22 * s), weight: .heavy))
                        .foregroundStyle(Palette.star)
                    Text("Done!")
                        .font(.system(size: TextSize.scaled(24 * s), weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 26 * s)
                .frame(height: 64 * s)
                .background(
                    ZStack {
                        Capsule().fill(Palette.greenShade).offset(y: 5 * s)
                        Capsule().fill(Palette.green)
                    }
                )
                .opacity(pad.isEmpty ? 0.45 : 1)
            }
            .buttonStyle(Bouncy())
            .disabled(pad.isEmpty)
            .accessibilityLabel("I'm done")
        }
    }

    // MARK: - Pencil case tray

    @ViewBuilder
    private func tray(_ screenScale: CGFloat, vertical: Bool) -> some View {
        let s = screenScale * 0.87      // the tray is a little smaller than the rest
        let tools = Group {
            ToolTile(kind: .pen, selected: pad.tool == .pen, s: s) { pad.tool = .pen }
            ToolTile(kind: .eraser, selected: pad.tool == .eraser, s: s) { pad.tool = .eraser }
        }
        let sizes = ForEach(WritingPad.Size.allCases, id: \.self) { size in
            SizeBlob(size: size, tool: pad.tool, selected: pad.size == size, s: s) { pad.size = size }
        }
        let actions = Group {
            ActionTile(icon: "arrow.uturn.backward", title: "Oops", enabled: pad.canUndo, s: s) { pad.undo() }
            ActionTile(icon: "doc.badge.plus", title: "New page", enabled: canAddPage, s: s) { turn(to: pad.pageCount) }
        }

        let content = Group {
            if vertical {
                VStack(spacing: 14 * s) {
                    tools
                    TrayDivider(vertical: false, s: s)
                    VStack(spacing: 10 * s) { sizes }
                    TrayDivider(vertical: false, s: s)
                    actions
                }
            } else {
                HStack(spacing: 14 * s) {
                    tools
                    TrayDivider(vertical: true, s: s)
                    HStack(spacing: 10 * s) { sizes }
                    TrayDivider(vertical: true, s: s)
                    actions
                }
            }
        }
        content
            .padding(16 * s)
            .background(
                RoundedRectangle(cornerRadius: 34 * s, style: .continuous)
                    .fill(Palette.tray)
                    .overlay(
                        RoundedRectangle(cornerRadius: 34 * s, style: .continuous)
                            .strokeBorder(Palette.trayBorder, lineWidth: 3 * s)
                    )
                    .shadow(color: Palette.trayBorder.opacity(0.35), radius: 0, y: 6 * s)
            )
            .animation(.spring(duration: 0.35, bounce: 0.35), value: pad.tool)
            .animation(.spring(duration: 0.35, bounce: 0.35), value: pad.size)
    }

    // MARK: - Notebook page

    private func notebook(_ s: CGFloat) -> some View {
        GeometryReader { box in
            ZStack(alignment: .top) {
                // Paper
                RoundedRectangle(cornerRadius: 30 * s, style: .continuous)
                    .fill(Palette.paper)
                    .shadow(color: .black.opacity(0.08), radius: 14 * s, y: 6 * s)

                // Coloured cover strip with spiral rings
                SpiralTop(s: s)

                ZStack {
                    HandwritingLines(s: s, guide: guideLetter)
                        .padding(.leading, 70 * s)
                        .padding(.trailing, 30 * s)
                    // Red margin line, like a school notebook
                    Rectangle()
                        .fill(Palette.margin.opacity(0.55))
                        .frame(width: 2.5 * s)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 52 * s)
                    CornerDoodles(s: s)
                }
                .padding(.top, 58 * s)
                .allowsHitTesting(false)

                // The live page. While a page turns it is swapped for pictures (the live canvas
                // always draws on top, so it would show through the turning page).
                WritingPadCanvas(pad: pad)
                    .padding(.top, 58 * s)
                    .clipShape(RoundedRectangle(cornerRadius: 30 * s, style: .continuous))
                    .opacity(flip == nil ? 1 : 0)
                    .accessibilityLabel("Writing page \(pad.current + 1). Write anything you like.")

                // The page that is turning, lifted over the rings.
                if let flip {
                    PageSheet(image: flip.under, s: s, guide: guideLetter)
                        .frame(width: box.size.width, height: max(box.size.height - 58 * s, 1))
                        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 30 * s, bottomTrailingRadius: 30 * s, style: .continuous))
                        .padding(.top, 58 * s)
                        .allowsHitTesting(false)
                    PageSheet(image: flip.image, s: s, guide: guideLetter)
                        .frame(width: box.size.width, height: max(box.size.height - 58 * s, 1))
                        .overlay(Color.black.opacity(0.18 * flipProgress))
                        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 30 * s, bottomTrailingRadius: 30 * s, style: .continuous))
                        .shadow(color: .black.opacity(0.18 * (1 - flipProgress)), radius: 18 * s, y: 10 * s)
                        .rotation3DEffect(.degrees(-flipProgress * 100), axis: (x: 1, y: 0, z: 0),
                                          anchor: .top, perspective: 0.45)
                        .opacity(flipProgress > 0.8 ? (1 - flipProgress) / 0.2 : 1)
                        .padding(.top, 58 * s)
                        .allowsHitTesting(false)
                }

                // Rings stay on top so the turning page looks bound to them.
                SpiralTop(s: s)
                    .opacity(flip == nil ? 0 : 1)

                // Page controls along the bottom of the page.
                VStack {
                    Spacer()
                    HStack(alignment: .bottom) {
                        PageCounter(current: pad.current, count: pad.pageCount, s: s,
                                    back: { turn(to: pad.current - 1) },
                                    forward: { turn(to: pad.current + 1) })
                            .padding(.leading, 70 * s)
                            .padding(.bottom, 16 * s)
                        Spacer()
                        PageCorner(isLast: pad.current == pad.pageCount - 1, invite: !pad.isEmpty, s: s) {
                            turn(to: pad.current + 1)
                        }
                        .disabled(!canTurnForward)
                        .opacity(canTurnForward ? 1 : 0.4)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 30 * s, style: .continuous))
            .onAppear { pad.fit(width: box.size.width, scale: s) }
            .onChange(of: box.size.width) { _, w in pad.fit(width: w, scale: s) }
        }
    }

    // MARK: - Actions

    private func done() {
        celebrate += 1
        speech.say(Self.praise[(celebrate - 1) % Self.praise.count])
        if let onFinish {
            Task {
                try? await Task.sleep(for: .seconds(2.2))
                onFinish()
            }
        }
    }

    /// A new page can be added unless the child is already on an empty last page.
    private var canAddPage: Bool { !(pad.current == pad.pageCount - 1 && pad.isEmpty) && pad.pageCount < WritingPad.maxPages }
    private var canTurnForward: Bool { pad.current < pad.pageCount - 1 || canAddPage }

    /// Turns to page `index` (the page after the last one is a new, empty page).
    /// Forward: the current page lifts up over the rings, showing the next one underneath.
    /// Back: the earlier page comes down over the current one. Pictures of the pages are used for
    /// the turn, so it stays smooth however much is written.
    private func turn(to index: Int) {
        guard flip == nil, index >= 0, index <= pad.pageCount, index != pad.current else { return }
        if index == pad.pageCount, !canAddPage { return }
        let forward = index > pad.current
        let curve = Animation.timingCurve(0.45, 0.05, 0.25, 1, duration: 0.75)
        if forward {
            flip = FlipSheet(image: pad.image(ofPage: pad.current), under: pad.image(ofPage: index))
            flipProgress = 0
            pad.show(page: index)
            withAnimation(curve) { flipProgress = 1 } completion: { flip = nil }
        } else {
            flip = FlipSheet(image: pad.image(ofPage: index), under: pad.image(ofPage: pad.current))
            flipProgress = 1
            withAnimation(curve) { flipProgress = 0 } completion: {
                pad.show(page: index)
                flip = nil
            }
        }
    }
}

// MARK: - Model

/// The page's PencilKit canvas and the few tools a child needs.
@Observable
final class WritingPad: NSObject, PKCanvasViewDelegate {
    enum Tool { case pen, eraser }

    enum Size: Int, CaseIterable {
        case thin, medium, thick
        var pen: CGFloat { [6, 11, 18][rawValue] }
        var eraser: CGFloat { [22, 40, 64][rawValue] }
        var name: String { ["Thin", "Medium", "Thick"][rawValue] }
    }

    var tool: Tool = .pen { didSet { applyTool() } }
    /// Each tool keeps its own thickness.
    private(set) var penSize: Size = .medium
    private(set) var eraserSize: Size = .medium
    /// The thickness of the tool in hand.
    var size: Size {
        get { tool == .pen ? penSize : eraserSize }
        set {
            if tool == .pen { penSize = newValue } else { eraserSize = newValue }
            applyTool()
        }
    }
    private(set) var canUndo = false
    private(set) var isEmpty = true

    /// Every page's writing (the page on screen lives in the canvas while it is shown).
    @ObservationIgnored private var pages: [PKDrawing] = [PKDrawing()]
    private(set) var current = 0
    private(set) var pageCount = 1
    static let maxPages = 30

    @ObservationIgnored let canvas = PKCanvasView()
    @ObservationIgnored private var width: CGFloat = 0
    @ObservationIgnored private var scale: CGFloat = 1

    static let ink = UIColor(red: 0.18, green: 0.22, blue: 0.36, alpha: 1)

    override init() {
        super.init()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.isScrollEnabled = false
        canvas.delegate = self
        #if targetEnvironment(simulator)
        canvas.drawingPolicy = .anyInput   // so it can be tried with the mouse
        #else
        canvas.drawingPolicy = .default    // follows "Only Draw with Apple Pencil"
        #endif
        applyTool()
    }

    /// Keeps the writing in place when the page changes size (rotation, Split View).
    func fit(width newWidth: CGFloat, scale newScale: CGFloat) {
        scale = newScale
        defer { applyTool() }
        guard newWidth > 0 else { return }
        if width > 0, abs(newWidth - width) > 1 {
            let t = CGAffineTransform(scaleX: newWidth / width, y: newWidth / width)
            pages[current] = canvas.drawing
            pages = pages.map { $0.transformed(using: t) }
            canvas.drawing = pages[current]
        }
        width = newWidth
    }

    func undo() {
        canvas.undoManager?.undo()
        refresh()
    }

    /// Shows page `index`, keeping the writing of the page being left. Index `pageCount` adds a
    /// new empty page at the end.
    func show(page index: Int) {
        pages[current] = canvas.drawing
        if index >= pages.count { pages.append(PKDrawing()) }
        current = min(max(index, 0), pages.count - 1)
        pageCount = pages.count
        canvas.drawing = pages[current]
        canvas.undoManager?.removeAllActions()   // undo belongs to the page in front
        refresh()
    }

    /// A picture of a page's writing, the size of the canvas (used for the page-turn).
    func image(ofPage index: Int) -> UIImage {
        let drawing = index == current ? canvas.drawing : (pages.indices.contains(index) ? pages[index] : PKDrawing())
        let bounds = canvas.bounds.isEmpty ? CGRect(x: 0, y: 0, width: 1, height: 1) : canvas.bounds
        return drawing.image(from: bounds, scale: canvas.traitCollection.displayScale)
    }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) { refresh() }

    private func refresh() {
        isEmpty = canvas.drawing.strokes.isEmpty
        canUndo = canvas.undoManager?.canUndo ?? false
    }

    private func applyTool() {
        switch tool {
        case .pen: canvas.tool = PKInkingTool(.monoline, color: Self.ink, width: penSize.pen * scale)
        case .eraser: canvas.tool = PKEraserTool(.bitmap, width: eraserSize.eraser * scale)
        }
    }
}

private struct WritingPadCanvas: UIViewRepresentable {
    let pad: WritingPad
    func makeUIView(context: Context) -> PKCanvasView { pad.canvas }
    func updateUIView(_ uiView: PKCanvasView, context: Context) {}
}

// MARK: - Pages

struct FlipSheet {
    /// The page that turns.
    let image: UIImage
    /// The page underneath it.
    let under: UIImage
}

/// A page on its own (paper, lines, margin and writing) — what turns during a page flip.
private struct PageSheet: View {
    let image: UIImage
    let s: CGFloat
    var guide: Character? = nil
    var body: some View {
        ZStack {
            Palette.paper
            HandwritingLines(s: s, guide: guide)
                .padding(.leading, 70 * s)
                .padding(.trailing, 30 * s)
            Rectangle()
                .fill(Palette.margin.opacity(0.55))
                .frame(width: 2.5 * s)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 52 * s)
            Image(uiImage: image)
                .resizable()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// The folded corner at the bottom right: tap it to turn the page. When the page has writing it
/// gently wiggles and says "New page" (or "Next" if there is already a page after this one).
private struct PageCorner: View {
    let isLast: Bool
    let invite: Bool
    let s: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomTrailing) {
                // The fold
                CornerFold()
                    .fill(LinearGradient(colors: [Color(hex: 0xE9E3D3), Color(hex: 0xFFFDF3)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: .black.opacity(0.18), radius: 6 * s, x: -3 * s, y: -3 * s)
                    .frame(width: 110 * s, height: 110 * s)
                HStack(spacing: 6 * s) {
                    Text(isLast ? "New page" : "Next")
                        .font(.system(size: TextSize.scaled(17 * s), weight: .heavy, design: .rounded))
                    Image(systemName: isLast ? "plus" : "arrow.right")
                        .font(.system(size: TextSize.scaled(16 * s), weight: .heavy))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14 * s)
                .frame(height: 40 * s)
                .background(Capsule().fill(Palette.cover))
                .offset(x: -96 * s, y: -18 * s)
                .opacity(invite ? 1 : 0)
                .scaleEffect(invite ? 1 : 0.6, anchor: .trailing)
            }
            .frame(width: 260 * s, height: 110 * s, alignment: .bottomTrailing)
            .contentShape(Rectangle())
            // A gentle "turn me" wiggle while the page has writing on it.
            .phaseAnimator(invite ? [0.0, 1.0] : [0.0]) { content, phase in
                content
                    .rotationEffect(.degrees(-2.5 * phase), anchor: .bottomTrailing)
                    .scaleEffect(1 + 0.03 * phase, anchor: .bottomTrailing)
            } animation: { _ in .easeInOut(duration: 0.9) }
        }
        .buttonStyle(Bouncy())
        .animation(.spring(duration: 0.4, bounce: 0.35), value: invite)
        .accessibilityLabel(isLast ? "New page" : "Next page")
    }
}

/// A triangle in the bottom-right corner with a curled edge.
private struct CornerFold: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY), control: CGPoint(x: rect.midX - rect.width * 0.08, y: rect.midY - rect.height * 0.08))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// "‹ Page 2 / 3 ›" for looking back through the pages.
private struct PageCounter: View {
    let current: Int
    let count: Int
    let s: CGFloat
    let back: () -> Void
    let forward: () -> Void

    var body: some View {
        HStack(spacing: 4 * s) {
            Button(action: back) {
                Image(systemName: "chevron.left")
                    .font(.system(size: TextSize.scaled(18 * s), weight: .heavy))
                    .frame(width: 44 * s, height: 44 * s)
            }
            .disabled(current == 0)
            .opacity(current == 0 ? 0.3 : 1)
            .accessibilityLabel("Previous page")

            Text("Page \(current + 1) / \(count)")
                .font(.system(size: TextSize.scaled(17 * s), weight: .heavy, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.spring(duration: 0.3), value: current)

            Button(action: forward) {
                Image(systemName: "chevron.right")
                    .font(.system(size: TextSize.scaled(18 * s), weight: .heavy))
                    .frame(width: 44 * s, height: 44 * s)
            }
            .disabled(current >= count - 1)
            .opacity(current >= count - 1 ? 0.3 : 1)
            .accessibilityLabel("Next page")
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, 6 * s)
        .background(Capsule().fill(.white.opacity(0.92)))
        .overlay(Capsule().strokeBorder(Palette.line.opacity(0.6), lineWidth: 1.5 * s))
        .buttonStyle(Bouncy())
        .opacity(count > 1 ? 1 : 0)
        .animation(.easeInOut(duration: 0.3), value: count)
    }
}

// MARK: - Tray pieces

/// A big tool in the pencil case: a real-looking pencil or a pink eraser. The one in hand pops
/// up out of the case and wiggles.
private struct ToolTile: View {
    let kind: WritingPad.Tool
    let selected: Bool
    let s: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4 * s) {
                Group {
                    if kind == .pen { PencilArt(s: s) } else { EraserArt(s: s) }
                }
                .frame(width: 96 * s, height: 96 * s)
                .rotationEffect(.degrees(selected ? -8 : 0))
                .offset(y: selected ? -6 * s : 0)
                .keyframeAnimator(initialValue: 0.0, trigger: selected) { content, a in
                    content.rotationEffect(.degrees(a))
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(8, duration: 0.1)
                        CubicKeyframe(-6, duration: 0.12)
                        CubicKeyframe(0, duration: 0.14)
                    }
                }
                Text(kind == .pen ? "Pencil" : "Eraser")
                    .font(.system(size: TextSize.scaled(17 * s), weight: .heavy, design: .rounded))
                    .foregroundStyle(selected ? Palette.ink : Palette.label)
            }
            .frame(width: 120 * s, height: 136 * s)
            .background(
                RoundedRectangle(cornerRadius: 26 * s, style: .continuous)
                    .fill(selected ? .white : .clear)
                    .overlay(
                        RoundedRectangle(cornerRadius: 26 * s, style: .continuous)
                            .strokeBorder(selected ? Palette.green : .clear, lineWidth: 4 * s)
                    )
            )
        }
        .buttonStyle(Bouncy())
        .accessibilityLabel(kind == .pen ? "Pencil" : "Eraser")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Thickness: a blob drawn in the tool's own look (dark ink for the pencil, pink for the eraser).
private struct SizeBlob: View {
    let size: WritingPad.Size
    let tool: WritingPad.Tool
    let selected: Bool
    let s: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle()
                .fill(tool == .pen ? Palette.ink : Palette.eraser)
                .overlay(Circle().strokeBorder(tool == .pen ? .clear : Palette.eraserEdge, lineWidth: 2 * s))
                .frame(width: [14, 24, 36][size.rawValue] * s, height: [14, 24, 36][size.rawValue] * s)
                .frame(width: 72 * s, height: 62 * s)
                .background(
                    Capsule()
                        .fill(selected ? .white : .clear)
                        .overlay(Capsule().strokeBorder(selected ? Palette.green : .clear, lineWidth: 3.5 * s))
                )
                .scaleEffect(selected ? 1.06 : 1)
        }
        .buttonStyle(Bouncy())
        .accessibilityLabel("\(size.name) \(tool == .pen ? "pencil" : "eraser")")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct ActionTile: View {
    let icon: String
    let title: String
    let enabled: Bool
    let s: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4 * s) {
                Image(systemName: icon)
                    .font(.system(size: TextSize.scaled(24 * s), weight: .heavy))
                    .frame(width: 56 * s, height: 56 * s)
                    .background(Circle().fill(.white))
                Text(title)
                    .font(.system(size: TextSize.scaled(14 * s), weight: .heavy, design: .rounded))
            }
            .foregroundStyle(Palette.ink.opacity(enabled ? 1 : 0.3))
            .frame(width: 100 * s)
        }
        .buttonStyle(Bouncy())
        .disabled(!enabled)
        .accessibilityLabel(title == "Oops" ? "Undo" : title)
    }
}

private struct TrayDivider: View {
    let vertical: Bool
    let s: CGFloat
    var body: some View {
        Capsule()
            .fill(Palette.trayBorder.opacity(0.6))
            .frame(width: vertical ? 3 * s : 70 * s, height: vertical ? 70 * s : 3 * s)
    }
}

/// A yellow pencil drawn diagonally: pink eraser end, metal band, wood tip and dark point.
private struct PencilArt: View {
    let s: CGFloat
    var body: some View {
        Canvas { ctx, size in
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.rotate(by: .degrees(-45))
            let w = size.width * 0.9, h = size.width * 0.22
            let x0 = -w / 2
            // eraser cap
            ctx.fill(Path(roundedRect: CGRect(x: x0, y: -h / 2, width: w * 0.14, height: h), cornerRadius: h * 0.35),
                     with: .color(Palette.eraser))
            // metal band
            ctx.fill(Path(CGRect(x: x0 + w * 0.12, y: -h / 2, width: w * 0.08, height: h)), with: .color(Color(hex: 0xC9CDD6)))
            // body with a stripe
            ctx.fill(Path(CGRect(x: x0 + w * 0.2, y: -h / 2, width: w * 0.55, height: h)), with: .color(Color(hex: 0xF7C948)))
            ctx.fill(Path(CGRect(x: x0 + w * 0.2, y: -h * 0.08, width: w * 0.55, height: h * 0.16)), with: .color(Color(hex: 0xE8AE2E)))
            // wood cone
            var cone = Path()
            cone.move(to: CGPoint(x: x0 + w * 0.75, y: -h / 2))
            cone.addLine(to: CGPoint(x: x0 + w, y: 0))
            cone.addLine(to: CGPoint(x: x0 + w * 0.75, y: h / 2))
            cone.closeSubpath()
            ctx.fill(cone, with: .color(Color(hex: 0xF3D7AE)))
            // graphite point
            var tip = Path()
            tip.move(to: CGPoint(x: x0 + w * 0.9, y: -h * 0.2))
            tip.addLine(to: CGPoint(x: x0 + w, y: 0))
            tip.addLine(to: CGPoint(x: x0 + w * 0.9, y: h * 0.2))
            tip.closeSubpath()
            ctx.fill(tip, with: .color(Palette.ink))
        }
    }
}

/// A classic pink eraser with a blue sleeve, tilted.
private struct EraserArt: View {
    let s: CGFloat
    var body: some View {
        Canvas { ctx, size in
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.rotate(by: .degrees(-30))
            let w = size.width * 0.78, h = size.width * 0.36
            let body = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
            ctx.fill(Path(roundedRect: body, cornerRadius: h * 0.28), with: .color(Palette.eraser))
            ctx.stroke(Path(roundedRect: body, cornerRadius: h * 0.28), with: .color(Palette.eraserEdge), lineWidth: 2)
            ctx.fill(Path(CGRect(x: -w * 0.05, y: -h / 2, width: w * 0.42, height: h)), with: .color(Color(hex: 0x6FA3DF)))
            ctx.fill(Path(CGRect(x: -w * 0.05, y: -h * 0.06, width: w * 0.42, height: h * 0.12)), with: .color(.white.opacity(0.5)))
        }
    }
}

// MARK: - Notebook pieces

/// Blue cover strip along the top with spiral rings.
private struct SpiralTop: View {
    let s: CGFloat
    var body: some View {
        GeometryReader { geo in
            let fit = geo.size.width / max(54 * s, 1)
            let count = fit.isFinite ? min(max(Int(fit), 4), 60) : 4
            ZStack(alignment: .top) {
                UnevenRoundedRectangle(topLeadingRadius: 30 * s, topTrailingRadius: 30 * s, style: .continuous)
                    .fill(Palette.cover)
                    .frame(height: 40 * s)
                HStack(spacing: 0) {
                    ForEach(0..<count, id: \.self) { _ in
                        Capsule()
                            .fill(LinearGradient(colors: [.white, Color(hex: 0xC9CDD6)], startPoint: .top, endPoint: .bottom))
                            .overlay(Capsule().strokeBorder(Color(hex: 0x9AA1AE), lineWidth: 1.5 * s))
                            .frame(width: 14 * s, height: 44 * s)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 30 * s)
                .offset(y: 14 * s)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Handwriting rows down the page: solid top line, dashed middle line, solid baseline, then a
/// gap for the tails of letters like g and y.
private struct HandwritingLines: View {
    let s: CGFloat
    var guide: Character? = nil

    var body: some View {
        Canvas { context, size in
            let gap = 60 * s
            let row = gap * 3.3
            guard row > 1, size.height.isFinite else { return }
            let rows = min(max(Int((size.height - 30 * s) / row), 1), 20)
            let used = CGFloat(rows) * row - gap * 1.3
            var y = (size.height - used) / 2
            for _ in 0..<rows {
                // Soft band behind the letter zone helps the eye find where to write.
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: gap * 2)),
                             with: .color(Palette.band.opacity(0.35)))
                for (offset, dashed) in [(0.0, false), (gap, true), (gap * 2, false)] {
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: y + offset))
                    line.addLine(to: CGPoint(x: size.width, y: y + offset))
                    context.stroke(line, with: .color(dashed ? Palette.lineSoft : Palette.line),
                                   style: StrokeStyle(lineWidth: (dashed ? 1.6 : 2.2) * s, lineCap: .round,
                                                      dash: dashed ? [10 * s, 9 * s] : []))
                }
                // A faint model of the letter (capital and small) at the start of each row.
                if let guide {
                    let size = gap * 2 / 0.72
                    let model = Text("\(String(guide).uppercased())  \(String(guide).lowercased())")
                        .font(.system(size: TextSize.scaled(size), weight: .bold, design: .rounded))
                        .foregroundStyle(Palette.ink.opacity(0.16))
                    context.draw(model, at: CGPoint(x: 18 * s, y: y + gap * 2 + size * 0.21), anchor: .bottomLeading)
                }
                y += row
            }
        }
    }
}

/// A few quiet doodles in the corners (from the Figma page): a star and a leaf.
private struct CornerDoodles: View {
    let s: CGFloat
    var body: some View {
        ZStack {
            Image(systemName: "star")
                .font(.system(size: TextSize.scaled(44 * s), weight: .bold))
                .foregroundStyle(Palette.star.opacity(0.45))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(22 * s)
            Image(systemName: "leaf.fill")
                .font(.system(size: TextSize.scaled(34 * s)))
                .foregroundStyle(Palette.green.opacity(0.35))
                .rotationEffect(.degrees(-20))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .padding(.leading, 70 * s)
                .padding(.bottom, 18 * s)
        }
    }
}

// MARK: - Background & celebration

private struct KidsBackground: View {
    var body: some View {
        ZStack {
            Palette.background
            // A few soft confetti dots
            GeometryReader { geo in
                let dots: [(CGFloat, CGFloat, CGFloat, Color)] = [
                    (0.04, 0.9, 26, Palette.star), (0.96, 0.12, 20, Palette.eraser),
                    (0.97, 0.94, 30, Palette.cover), (0.02, 0.35, 16, Palette.green),
                ]
                ForEach(0..<dots.count, id: \.self) { i in
                    let d = dots[i]
                    Circle().fill(d.3.opacity(0.35))
                        .frame(width: d.2, height: d.2)
                        .position(x: geo.size.width * d.0, y: geo.size.height * d.1)
                }
            }
        }
        .ignoresSafeArea()
    }
}

/// Stars shower down from the top when the child taps "Done!".
private struct StarBurst: View {
    let trigger: Int
    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(0..<18, id: \.self) { i in
                    FallingStar(index: i, size: geo.size)
                }
            }
            .id(trigger)
        }
        .ignoresSafeArea()
    }
}

private struct FallingStar: View {
    let index: Int
    let size: CGSize
    @State private var fall = false

    var body: some View {
        let x = size.width * (0.08 + 0.84 * CGFloat((index * 37) % 18) / 17)
        Image(systemName: index.isMultiple(of: 3) ? "sparkle" : "star.fill")
            .font(.system(size: TextSize.scaled(CGFloat(22 + (index * 7) % 20))))
            .foregroundStyle([Palette.star, Palette.green, Palette.eraser, Palette.cover][index % 4])
            .rotationEffect(.degrees(fall ? Double(index * 40) : 0))
            .position(x: x, y: fall ? size.height * 0.75 : -30)
            .opacity(fall ? 0 : 1)
            .onAppear {
                withAnimation(.easeIn(duration: 1.4).delay(Double(index % 6) * 0.06)) { fall = true }
            }
    }
}

private struct Bouncy: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.5), value: configuration.isPressed)
    }
}

private enum Palette {
    static let background = Color(hex: 0xFFF6E4)
    static let ink = Color(hex: 0x2D3A5C)
    static let label = Color(hex: 0x8A8577)
    static let green = Color(hex: 0x6FA85A)
    static let greenShade = Color(hex: 0x4F8540)
    static let star = Color(hex: 0xF5B83D)
    static let tray = Color(hex: 0xFFE2B8)
    static let trayBorder = Color(hex: 0xE9B97A)
    static let eraser = Color(hex: 0xF4A6B5)
    static let eraserEdge = Color(hex: 0xD97C90)
    static let paper = Color(hex: 0xFFFEF8)
    static let cover = Color(hex: 0x7FB4E8)
    static let margin = Color(hex: 0xE8857A)
    static let band = Color(hex: 0xEAF3FB)
    static let line = Color(hex: 0xB9C7D6)
    static let lineSoft = Color(hex: 0xCCD7E2)
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { WritingPadView() }
}
