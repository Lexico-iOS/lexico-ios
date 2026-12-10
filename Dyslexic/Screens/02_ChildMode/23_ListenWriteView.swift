// 23 · Listen & Write
// Figma: Group 169 (page "version 2")
//
// "Hear the sound. Write the letter on the board."
// Five questions. The sound plays on its own (tap the big speaker to hear it again); the child
// writes the letter in the box with the Apple Pencil (or a finger), then taps Next.
// • The iPad's own handwriting recognition (on-device, Vision) reads the letter. If it matches:
//   "Great! That's d!". If not: a gentle "Good try! This is d." and the letter is shown — never
//   a red cross.
// • Undo takes back the last stroke; Erase clears the box.
// • Skip moves on to the next question (for when the sound can't be heard).

import PencilKit
import SwiftUI
import Vision

struct ListenWriteView: View {
    /// Called after the last question (used by the learning journey).
    var onFinish: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var speech = SpeechService.shared
    @State private var board = LetterBoard()

    @State private var index = 0
    @State private var playing = false
    @State private var checking = false
    @State private var result: Result?
    @State private var showIntro = true
    @State private var finished = false
    @State private var flow: Task<Void, Never>?

    enum Result: Equatable { case right, shown }

    private static let questions = ["d", "a", "m", "s", "t"]
    private static let sounds = ["a": "ah", "d": "duh", "m": "mmm", "s": "sss", "t": "tuh"]
    private var target: String { Self.questions[index] }

    var body: some View {
        GeometryReader { geo in
            let portrait = geo.size.height > geo.size.width
            let s = portrait ? min(geo.size.width / 1024, geo.size.height / 1366)
                             : min(geo.size.width / 1366, geo.size.height / 1024)
            ZStack {
                ListenWriteBackground()
                VStack(spacing: 0) {
                    header(s)
                    card(s)
                        .padding(.top, 22 * s)
                    Text("You can listen again as many times as you need.")
                        .font(.system(size: TextSize.scaled(16 * s), weight: .medium))
                        .foregroundStyle(Palette.muted)
                        .padding(.top, 22 * s)
                }
                .padding(.horizontal, portrait ? 40 * s : 100 * s)
                .padding(.vertical, 30 * s)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: result == .right)
        .activityIntro($showIntro,
                       message: "Listen, then write the letter here!",
                       voice: "Listen to the sound. Then write the letter in the box, and tap Next.",
                       icon: "pencil.tip") {
            playSound(after: 0.2)
        }
        // Skip sits above the intro so it always works.
        .overlay(alignment: .topTrailing) {
            GeometryReader { geo in
                let s = min(max(geo.size.width, geo.size.height) / 1366, min(geo.size.width, geo.size.height) / 1024)
                skipButton(s)
                    .padding(.top, 30 * s)
                    .padding(.trailing, 40 * s)
                    .frame(maxWidth: .infinity, alignment: .topTrailing)
            }
        }
        .task {
            var lines = ["Good job! You finished Listen and Write!"]
            for q in Self.questions { lines += [soundLine(q), "Great! That's \(q)!", "Good try! This is \(q)."] }
            speech.prefetch(lines: lines)
        }
        .onDisappear {
            flow?.cancel()
            speech.stop()
        }
    }

    // MARK: - Header

    private func header(_ s: CGFloat) -> some View {
        ZStack {
            VStack(spacing: 6 * s) {
                Text("Listen & Write")
                    .font(.system(size: TextSize.scaled(44 * s), weight: .heavy, design: .rounded))
                    .foregroundStyle(Palette.ink)
                Text("Hear the sound. Write the letter on the board.")
                    .font(.system(size: TextSize.scaled(19 * s), weight: .medium))
                    .foregroundStyle(Palette.muted)
            }
        }
    }

    // MARK: - Card

    private func card(_ s: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text("QUESTION \(String(format: "%02d", min(index + 1, Self.questions.count))) / \(String(format: "%02d", Self.questions.count))")
                    .font(.system(size: TextSize.scaled(16 * s), weight: .heavy, design: .rounded))
                    .tracking(0.8 * s)
                    .foregroundStyle(Palette.purple)
                    .contentTransition(.numericText())
                Spacer()
            }
            .padding(.bottom, 4 * s)

            Text("Tap to hear the sound")
                .font(.system(size: TextSize.scaled(21 * s), weight: .bold, design: .rounded))
                .foregroundStyle(Palette.ink)
            Button { playSound(after: 0) } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: TextSize.scaled(44 * s), weight: .bold))
                    .foregroundStyle(.white)
                    .symbolEffect(.variableColor.iterative, options: .repeating, isActive: playing)
                    .frame(width: 112 * s, height: 112 * s)
                    .background(Circle().fill(LinearGradient(colors: [Color(hex: 0x9479D8), Color(hex: 0x6D54B7)], startPoint: .top, endPoint: .bottom)))
                    .padding(12 * s)
                    .background(Circle().fill(Palette.lavender))
                    .scaleEffect(playing ? 1.06 : 1)
                    .animation(.spring(duration: 0.4, bounce: 0.4), value: playing)
            }
            .buttonStyle(Squish())
            .padding(.top, 10 * s)
            .accessibilityLabel("Hear the sound")
            Text("Replay sound")
                .font(.system(size: TextSize.scaled(14 * s), weight: .semibold))
                .foregroundStyle(Palette.muted)
                .padding(.top, 6 * s)

            HStack(alignment: .top, spacing: 24 * s) {
                writingBox(s)
                    .introTarget()
                VStack(spacing: 18 * s) {
                    SideButton(icon: "arrow.uturn.backward", title: "Undo", enabled: board.canUndo, s: s) { board.undo() }
                    SideButton(icon: "eraser.fill", title: "Erase", enabled: !board.isEmpty, s: s) { board.clear() }
                }
            }
            .padding(.top, 22 * s)

            Button(action: next) {
                HStack(spacing: 10 * s) {
                    Text(index == Self.questions.count - 1 ? "Finish" : "Next")
                    Image(systemName: "arrow.right")
                }
                .font(.system(size: TextSize.scaled(22 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 40 * s)
                .frame(height: 64 * s)
                .background(Capsule().fill(LinearGradient(colors: [Color(hex: 0x8B6FD6), Color(hex: 0x6A4FC0)], startPoint: .leading, endPoint: .trailing)))
                .shadow(color: Palette.purple.opacity(0.3), radius: 8 * s, y: 4 * s)
                .opacity(board.isEmpty || checking || finished ? 0.45 : 1)
            }
            .buttonStyle(Squish())
            .disabled(board.isEmpty || checking || finished)
            .padding(.top, 24 * s)
        }
        .padding(.horizontal, 50 * s)
        .padding(.vertical, 30 * s)
        .background(RoundedRectangle(cornerRadius: 40 * s, style: .continuous).fill(.white))
        .shadow(color: Palette.purple.opacity(0.06), radius: 20 * s, y: 8 * s)
    }

    private func writingBox(_ s: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26 * s, style: .continuous)
                .fill(Palette.paper)
            RoundedRectangle(cornerRadius: 26 * s, style: .continuous)
                .strokeBorder(Palette.lavenderLine, lineWidth: 3 * s)
            RoundedRectangle(cornerRadius: 20 * s, style: .continuous)
                .strokeBorder(Palette.lavenderLine.opacity(0.6), lineWidth: 1.5 * s)
                .padding(10 * s)
            // Writing guides: dashed middle line and solid baseline.
            VStack(spacing: 0) {
                Spacer()
                DashedLine().stroke(Palette.lavenderLine, style: StrokeStyle(lineWidth: 1.5 * s, dash: [10 * s, 8 * s]))
                    .frame(height: 1)
                Spacer()
                Rectangle().fill(Palette.lavenderLine).frame(height: 2 * s)
                    .padding(.bottom, 34 * s)
            }
            .padding(.horizontal, 30 * s)
            if board.isEmpty && result == nil {
                Text("Write your letter here")
                    .font(.system(size: TextSize.scaled(20 * s), weight: .medium))
                    .foregroundStyle(Palette.muted.opacity(0.7))
            }
            LetterBoardCanvas(board: board)
                .clipShape(RoundedRectangle(cornerRadius: 26 * s, style: .continuous))
            if let result {
                resultBadge(result, s: s)
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
            }
        }
        .frame(width: 800 * s, height: 330 * s)
        .animation(.spring(duration: 0.45, bounce: 0.35), value: result)
    }

    /// Shown over the box after Next: praise, or the correct letter to look at.
    private func resultBadge(_ result: Result, s: CGFloat) -> some View {
        VStack(spacing: 8 * s) {
            Text(target)
                .font(.system(size: TextSize.scaled(150 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(result == .right ? Color(hex: 0x5C9548) : Palette.purple)
            Text(result == .right ? "Great! That's \(target)!" : "Good try! This is \(target).")
                .font(.system(size: TextSize.scaled(24 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(result == .right ? Color(hex: 0x4E7A3E) : Palette.purple)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 26 * s, style: .continuous)
            .fill((result == .right ? Color(hex: 0xE3EED9) : Palette.lavender).opacity(0.96)))
    }

    // MARK: - Flow

    private func playSound(after delay: Double) {
        guard !finished else { return }
        run {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            playing = true
            speech.say(soundLine(target))
            await waitForSpeech()
            playing = false
        }
    }

    private func next() {
        guard !checking, !board.isEmpty else { return }
        checking = true
        let drawing = board.canvas.drawing
        let bounds = board.canvas.bounds
        let letter = target
        run {
            let text = await LetterReader.read(drawing, in: bounds)
            let right = text.lowercased().contains(letter)
            result = right ? .right : .shown
            speech.say(right ? "Great! That's \(letter)!" : "Good try! This is \(letter).")
            await waitForSpeech()
            try? await Task.sleep(for: .seconds(0.6))
            guard !Task.isCancelled else { return }
            advance()
        }
    }

    private func skipButton(_ s: CGFloat) -> some View {
        Button(action: skip) {
            HStack(spacing: 6 * s) {
                Text("Skip")
                Image(systemName: "forward.fill").font(.system(size: TextSize.scaled(14 * s), weight: .bold))
            }
            .font(.system(size: TextSize.scaled(19 * s), weight: .heavy, design: .rounded))
            .foregroundStyle(Palette.purple)
            .padding(.horizontal, 24 * s)
            .frame(height: 52 * s)
            .background(Capsule().fill(.white))
            .shadow(color: Palette.purple.opacity(0.1), radius: 6 * s, y: 3 * s)
        }
        .buttonStyle(Squish())
        .disabled(finished)
        .accessibilityHint("Skips this question")
    }

    private func skip() {
        guard !finished else { return }
        showIntro = false
        speech.stop()
        advance()
    }

    private func advance() {
        checking = false
        result = nil
        board.clear(registerUndo: false)
        if index < Self.questions.count - 1 {
            withAnimation(.spring(duration: 0.4)) { index += 1 }
            playSound(after: 0.4)
        } else {
            finished = true
            run {
                speech.say("Good job! You finished Listen and Write!")
                await waitForSpeech()
                guard !Task.isCancelled else { return }
                if let onFinish { onFinish() } else { dismiss() }
            }
        }
    }

    private func run(_ work: @escaping @MainActor () async -> Void) {
        flow?.cancel()
        playing = false
        flow = Task { await work() }
    }

    private func waitForSpeech() async {
        try? await Task.sleep(for: .milliseconds(250))
        var waited = 0
        while speech.isBusy, waited < 80, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
            waited += 1
        }
    }

    private func soundLine(_ l: String) -> String { "\(Self.sounds[l] ?? l)." }
}

// MARK: - Handwriting

/// The small PencilKit board for one letter.
@Observable
final class LetterBoard: NSObject, PKCanvasViewDelegate {
    @ObservationIgnored let canvas = PKCanvasView()
    private(set) var isEmpty = true
    private(set) var canUndo = false

    override init() {
        super.init()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.isScrollEnabled = false
        canvas.delegate = self
        canvas.tool = PKInkingTool(.monoline, color: UIColor(red: 0.27, green: 0.22, blue: 0.5, alpha: 1), width: 14)
        #if targetEnvironment(simulator)
        canvas.drawingPolicy = .anyInput
        #else
        canvas.drawingPolicy = .default
        #endif
    }

    func undo() { canvas.undoManager?.undo(); refresh() }

    func clear(registerUndo: Bool = true) {
        let old = canvas.drawing
        if registerUndo, !old.strokes.isEmpty {
            canvas.undoManager?.registerUndo(withTarget: self) { b in b.canvas.drawing = old; b.refresh() }
        } else {
            canvas.undoManager?.removeAllActions()
        }
        canvas.drawing = PKDrawing()
        refresh()
    }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) { refresh() }

    private func refresh() {
        isEmpty = canvas.drawing.strokes.isEmpty
        canUndo = canvas.undoManager?.canUndo ?? false
    }
}

private struct LetterBoardCanvas: UIViewRepresentable {
    let board: LetterBoard
    func makeUIView(context: Context) -> PKCanvasView { board.canvas }
    func updateUIView(_ uiView: PKCanvasView, context: Context) {}
}

/// Reads handwriting with the iPad's on-device text recognition.
enum LetterReader {
    nonisolated static func read(_ drawing: PKDrawing, in bounds: CGRect) async -> String {
        guard !drawing.strokes.isEmpty else { return "" }
        let area = drawing.bounds.insetBy(dx: -40, dy: -40)
        let ink = drawing.image(from: area, scale: 2)
        let size = area.size
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let picture = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            ink.draw(at: .zero)
        }
        guard let cg = picture.cgImage else { return "" }
        // Vision can call a request's completion handler AND throw from perform() when it fails,
        // which would resume the continuation twice (a crash). So run the request without a
        // completion handler and resume exactly once, after perform() returns or throws.
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = false
                request.minimumTextHeight = 0.1
                var text = ""
                do {
                    try VNImageRequestHandler(cgImage: cg).perform([request])
                    text = (request.results ?? [])
                        .compactMap { $0.topCandidates(3).map(\.string).joined(separator: " ") }
                        .joined(separator: " ")
                } catch {
                    text = ""
                }
                continuation.resume(returning: text)
            }
        }
    }
}

// MARK: - Pieces

private struct SideButton: View {
    let icon: String
    let title: String
    let enabled: Bool
    let s: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8 * s) {
                Image(systemName: icon)
                    .font(.system(size: TextSize.scaled(28 * s), weight: .bold))
                Text(title)
                    .font(.system(size: TextSize.scaled(17 * s), weight: .heavy, design: .rounded))
            }
            .foregroundStyle(Palette.purple.opacity(enabled ? 1 : 0.35))
            .frame(width: 150 * s, height: 110 * s)
            .background(RoundedRectangle(cornerRadius: 22 * s, style: .continuous).fill(Palette.lavender))
            .overlay(RoundedRectangle(cornerRadius: 22 * s, style: .continuous).strokeBorder(Palette.lavenderLine, lineWidth: 2 * s))
        }
        .buttonStyle(Squish())
        .disabled(!enabled)
    }
}

private struct DashedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}

private struct ListenWriteBackground: View {
    var body: some View {
        ZStack {
            Color(hex: 0xF1EEFB)
            Circle().fill(Color.white.opacity(0.5)).frame(width: 520).offset(x: 520, y: -380)
            Circle().fill(Color(hex: 0xE6E0F8).opacity(0.7)).frame(width: 420).offset(x: -560, y: 340)
        }
        .ignoresSafeArea()
    }
}

private struct Squish: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(duration: 0.2, bounce: 0.4), value: configuration.isPressed)
    }
}

private enum Palette {
    static let ink = Color(hex: 0x2B2552)
    static let muted = Color(hex: 0x8A86A3)
    static let purple = Color(hex: 0x6D54B7)
    static let lavender = Color(hex: 0xF1ECFC)
    static let lavenderLine = Color(hex: 0xD3C7F1)
    static let paper = Color(hex: 0xFFFFFF)
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { ListenWriteView() }
}
