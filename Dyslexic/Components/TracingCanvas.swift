import PencilKit
import SwiftUI

/// Apple Pencil writing over dotted letters, and the check that decides when a letter has been
/// traced well enough.
///
/// The child writes on a PencilKit canvas. After every stroke, each unfinished letter is
/// checked: enough of its dotted outline must be covered by ink (`coverageNeeded`) without too
/// much scribbling around it (`strayAllowed`). A finished letter's ink turns green.
///
/// Finger drawing follows the iPad's own setting: with "Only Draw with Apple Pencil" on
/// (Settings → Apple Pencil), only the Pencil writes; otherwise a finger works too.
@Observable
final class TracingBoard: NSObject, PKCanvasViewDelegate {
    /// Letter boxes in board coordinates (multiplied by `scale` on screen).
    let letterRects: [CGRect]
    private(set) var done: [Bool]
    /// Called with the index of a letter that was just traced correctly.
    @ObservationIgnored var onLetterDone: (Int) -> Void = { _ in }
    /// Called when a stroke was mostly away from the dotted letters (a scribble or a line in
    /// the wrong place). That stroke flashes red and is removed.
    @ObservationIgnored var onMistake: () -> Void = {}
    @ObservationIgnored private var strokeCount = 0

    @ObservationIgnored let canvas = PKCanvasView()
    @ObservationIgnored private var isRewriting = false
    @ObservationIgnored private(set) var scale: CGFloat = 1

    /// Share of the outline that must be inked (0…1).
    var coverageNeeded = 0.8
    /// Share of a letter's ink that may be away from the outline (0…1).
    var strayAllowed = 0.3

    static let inkColor = UIColor(red: 0.29, green: 0.33, blue: 0.62, alpha: 1)
    static let doneColor = UIColor(red: 0.30, green: 0.66, blue: 0.29, alpha: 1)

    var doneCount: Int { done.filter { $0 }.count }
    var allDone: Bool { !done.contains(false) }
    /// The next letter to trace (shows the green start dot).
    var nextIndex: Int? { done.firstIndex(of: false) }

    init(letterRects: [CGRect]) {
        self.letterRects = letterRects
        done = Array(repeating: false, count: letterRects.count)
        super.init()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        #if targetEnvironment(simulator)
        canvas.drawingPolicy = .anyInput   // so it can be tried with the mouse
        #else
        canvas.drawingPolicy = .default    // follows "Only Draw with Apple Pencil"
        #endif
        canvas.isScrollEnabled = false
        canvas.showsVerticalScrollIndicator = false
        canvas.showsHorizontalScrollIndicator = false
        canvas.delegate = self
        updateTool()
    }

    /// Keeps the ink lined up with the letters when the screen size or rotation changes.
    func setScale(_ newScale: CGFloat) {
        guard newScale > 0, abs(newScale - scale) > 0.001 else { return }
        let ratio = newScale / scale
        scale = newScale
        isRewriting = true
        canvas.drawing = canvas.drawing.transformed(using: CGAffineTransform(scaleX: ratio, y: ratio))
        isRewriting = false
        updateTool()
    }

    func clear() {
        isRewriting = true
        canvas.drawing = PKDrawing()
        strokeCount = 0
        isRewriting = false
        done = Array(repeating: false, count: letterRects.count)
    }

    private func updateTool() {
        canvas.tool = PKInkingTool(.pen, color: Self.inkColor, width: 11 * scale)
    }

    // MARK: - Checking

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        guard !isRewriting else { return }
        let strokes = canvas.drawing.strokes
        defer { strokeCount = canvas.drawing.strokes.count }
        if strokes.count > strokeCount, let newest = strokes.last, isMistake(newest) {
            reject(newest)
            onMistake()
            return
        }
        check()
    }

    /// True when most of the stroke is far from every unfinished dotted letter.
    private func isMistake(_ stroke: PKStroke) -> Bool {
        let points = stroke.path.interpolatedPoints(by: .distance(3 * scale)).map { $0.location.applying(stroke.transform) }
        guard points.count >= 4 else { return false }   // a dot or tiny tick is ignored
        let outlines = letterRects.indices.filter { !done[$0] }.map { i -> (CGRect, [CGPoint], CGFloat) in
            let box = letterRects[i].applying(CGAffineTransform(scaleX: scale, y: scale))
            return (box, Self.dOutline(in: box, spacing: 6 * scale), box.height * 0.14 * 1.6)
        }
        guard !outlines.isEmpty else { return false }
        let near = points.filter { p in
            outlines.contains { box, outline, reach in
                box.insetBy(dx: -reach, dy: -reach).contains(p) &&
                    outline.contains { hypot($0.x - p.x, $0.y - p.y) <= reach }
            }
        }
        return Double(near.count) / Double(points.count) < 0.5
    }

    /// Shows a wrong stroke in soft red for a moment, then removes it.
    private func reject(_ stroke: PKStroke) {
        let red = PKInk(.pen, color: UIColor(red: 0.90, green: 0.42, blue: 0.40, alpha: 1))
        var strokes = canvas.drawing.strokes
        guard let index = strokes.lastIndex(where: { $0.renderBounds == stroke.renderBounds }) else { return }
        strokes[index] = PKStroke(ink: red, path: stroke.path, transform: stroke.transform, mask: stroke.mask)
        isRewriting = true
        canvas.drawing = PKDrawing(strokes: strokes)
        isRewriting = false
        let bounds = stroke.renderBounds
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.5))
            var current = self.canvas.drawing.strokes
            current.removeAll { $0.renderBounds == bounds }
            self.isRewriting = true
            self.canvas.drawing = PKDrawing(strokes: current)
            self.strokeCount = current.count
            self.isRewriting = false
        }
    }

    private func check() {
        let strokes = strokePoints()
        for (i, rect) in letterRects.enumerated() where !done[i] {
            let box = rect.applying(CGAffineTransform(scaleX: scale, y: scale))
            let tolerance = box.height * 0.14
            let area = box.insetBy(dx: -tolerance, dy: -tolerance)
            // Every stroke that touches this letter counts, all of it, so a scribble that
            // wanders far outside the letter counts against it.
            let mine = strokes.filter { $0.contains { area.contains($0) } }.flatMap { $0 }
            guard mine.count > 8 else { continue }

            let outline = Self.dOutline(in: box, spacing: 4 * scale)
            let covered = outline.filter { p in mine.contains { hypot($0.x - p.x, $0.y - p.y) <= tolerance } }
            let coverage = Double(covered.count) / Double(outline.count)
            let stray = mine.filter { p in !outline.contains { hypot($0.x - p.x, $0.y - p.y) <= tolerance * 1.5 } }
            let strayShare = Double(stray.count) / Double(mine.count)

            if coverage >= coverageNeeded, strayShare <= strayAllowed {
                done[i] = true
                recolor(area: area)
                onLetterDone(i)
            }
        }
    }

    /// The ink of each stroke as points on screen.
    private func strokePoints() -> [[CGPoint]] {
        canvas.drawing.strokes.map { stroke in
            stroke.path.interpolatedPoints(by: .distance(3 * scale)).map { $0.location.applying(stroke.transform) }
        }
    }

    /// Turns the ink of a finished letter green.
    private func recolor(area: CGRect) {
        let green = PKInk(.pen, color: Self.doneColor)
        var strokes = canvas.drawing.strokes
        for (n, stroke) in strokes.enumerated() {
            let b = stroke.renderBounds
            if area.contains(CGPoint(x: b.midX, y: b.midY)) {
                strokes[n] = PKStroke(ink: green, path: stroke.path, transform: stroke.transform, mask: stroke.mask)
            }
        }
        isRewriting = true
        canvas.drawing = PKDrawing(strokes: strokes)
        isRewriting = false
    }

    // MARK: - Letter shape

    /// Evenly spaced points along a capital D in `r`: the stem (top to bottom), then the bowl
    /// (from the top, round to the bottom).
    static func dOutline(in r: CGRect, spacing: CGFloat) -> [CGPoint] {
        dStem(in: r, spacing: spacing) + dBowl(in: r, spacing: spacing)
    }

    /// Stroke 1 of a D: straight down from the top.
    static func dStem(in r: CGRect, spacing: CGFloat) -> [CGPoint] {
        dStrokes(in: r, spacing: spacing).stem
    }

    /// Stroke 2 of a D: from the top, along and round the curve, back to the bottom of the stem.
    static func dBowl(in r: CGRect, spacing: CGFloat) -> [CGPoint] {
        dStrokes(in: r, spacing: spacing).bowl
    }

    private static func dStrokes(in r: CGRect, spacing: CGFloat) -> (stem: [CGPoint], bowl: [CGPoint]) {
        var points: [CGPoint] = []
        func line(_ a: CGPoint, _ b: CGPoint) {
            let n = max(Int(hypot(b.x - a.x, b.y - a.y) / spacing), 1)
            for k in 0...n {
                let t = CGFloat(k) / CGFloat(n)
                points.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
            }
        }
        let topLeft = CGPoint(x: r.minX, y: r.minY)
        let bottomLeft = CGPoint(x: r.minX, y: r.maxY)
        let topJoin = CGPoint(x: r.minX + r.width * 0.38, y: r.minY)
        let bottomJoin = CGPoint(x: r.minX + r.width * 0.38, y: r.maxY)
        let c1 = CGPoint(x: r.maxX + r.width * 0.16, y: r.minY)
        let c2 = CGPoint(x: r.maxX + r.width * 0.16, y: r.maxY)

        line(topLeft, bottomLeft)
        let stem = points
        points = []
        line(topLeft, topJoin)
        // Bowl: cubic curve, sampled finely then thinned to the spacing.
        var last = topJoin
        for k in 1...200 {
            let t = CGFloat(k) / 200, u = 1 - t
            let p = CGPoint(
                x: u * u * u * topJoin.x + 3 * u * u * t * c1.x + 3 * u * t * t * c2.x + t * t * t * bottomJoin.x,
                y: u * u * u * topJoin.y + 3 * u * u * t * c1.y + 3 * u * t * t * c2.y + t * t * t * bottomJoin.y)
            if hypot(p.x - last.x, p.y - last.y) >= spacing { points.append(p); last = p }
        }
        line(bottomJoin, bottomLeft)
        return (stem, points)
    }
}

/// Shows the board's PencilKit canvas in SwiftUI.
struct TracingCanvas: UIViewRepresentable {
    let board: TracingBoard

    func makeUIView(context: Context) -> PKCanvasView { board.canvas }
    func updateUIView(_ uiView: PKCanvasView, context: Context) {}
}
