//
//  SoundSafariView.swift
//  Lexico
//
//  "Sound Safari": the child says each letter of the glowing word into the mic.
//  Responsive: fluid layout that scales from iPad split view up to 13" landscape.
//  Requires iOS 17+, plus these Info.plist keys in the app target:
//    NSMicrophoneUsageDescription, NSSpeechRecognitionUsageDescription
//
//  Privacy (lexico-docs/security/Child-Data-Protection.md): recognition runs
//  on-device only, audio is never stored, transcripts are never logged.
//

import SwiftUI
import Speech
import AVFoundation

// MARK: - Screen

struct SoundSafariView: View {
    private let words = ["The", "quick", "brown", "fox", "jumps", "over", "the", "lazy", "dog."]

    @State private var index = 0
    @State private var finished = false
    @State private var listener = LetterListener()
    @State private var cheer = 0
    @State private var sad = 0
    @State private var mark: Mark?               // green tick / red cross on the glowing word
    @State private var misses = 0                // drives the tile's shake
    @State private var modelPlaying = false      // the voice is reading the word, then its letters
    @State private var flow: Task<Void, Never>?
    @State private var results: [Int: Bool] = [:]  // word index → read correctly?

    enum Mark { case right, wrong }

    private var word: String { words[min(index, words.count - 1)] }
    private var letters: [String] { LetterListener.letters(of: word) }

    var body: some View {
        GeometryReader { geo in
            // One scale factor for type and spacing: 1.0 at the 862 x 650 design, bigger on 13" iPads.
            let k = min(max(min(geo.size.width / 862, geo.size.height / 650), 0.78), 1.4)
            ZStack(alignment: .bottomTrailing) {
                SafariBackground(k: k)

                ScrollView {
                    content(k: k)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: geo.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)

                if geo.size.width >= 600 {
                    mascot(k: k)
                }
            }
        }
        .background(Safari.bgTop)
        .sensoryFeedback(.success, trigger: cheer)
        .sensoryFeedback(.warning, trigger: sad)
        .onAppear { presentWord(after: 0.8) }
        .onDisappear {
            flow?.cancel()
            listener.stop()
            LetterSound.shared.stop()
        }
    }

    private func content(k: CGFloat) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 34 * k)

            Text("Sound Safari")
                .font(.system(size: 30 * k, weight: .bold, design: .rounded))
                .foregroundStyle(Safari.title)
                .accessibilityAddTraits(.isHeader)
            Text("Say the sound of each letter in the highlighted word")
                .font(.system(size: 15 * k, weight: .semibold, design: .rounded))
                .foregroundStyle(Safari.subtitle)
                .multilineTextAlignment(.center)
                .padding(.top, 10 * k)

            hintCard(k: k).padding(.top, 26 * k)
            sentenceCard(k: k).padding(.top, 26 * k)
            micCard(k: k).padding(.top, 26 * k)

            Spacer(minLength: 64 * k)
        }
        .padding(.horizontal, 24)
    }

    // MARK: Hint card

    private func hintCard(k: CGFloat) -> some View {
        HStack(spacing: 12) {
            Button(action: playModel) {
                Image(systemName: "music.note")
                    .font(.system(size: 18 * k, weight: .semibold))
                    .foregroundStyle(Safari.purpleInk)
                    .frame(width: 44 * k, height: 44 * k)
                    .background(Circle().fill(Safari.lilacSoft))
            }
            .buttonStyle(PopButtonStyle())
            .accessibilityLabel("Hear how to say \(word.filter(\.isLetter))")

            VStack(spacing: 4 * k) {
                Text(finished ? "You read the whole sentence!" : index == 0 ? "Start with the glowing word!" : "Now the next glowing word!")
                    .font(.system(size: 18 * k, weight: .bold, design: .rounded))
                    .foregroundStyle(Safari.title)
                letterTrail(k: k)
            }
            .frame(maxWidth: .infinity)
            .contentTransition(.opacity)

            Color.clear.frame(width: 44 * k, height: 1)   // balances the button so text stays centred
        }
        .padding(.horizontal, 20 * k)
        .frame(maxWidth: 610 * k, minHeight: 66 * k)
        .background(card(radius: 20 * k))
    }

    /// "Say each letter sound: T → H → E", letters light up as the child says them.
    private func letterTrail(k: CGFloat) -> some View {
        let heard = finished ? 0 : listener.heard
        var line = Text("Say each letter sound: ").foregroundStyle(Safari.subtitle)
        for (i, letter) in letters.enumerated() {
            let done = i < heard
            line = line + Text(letter)
                .foregroundStyle(done ? Safari.gold : Safari.subtitle)
                .fontWeight(done ? .heavy : .semibold)
            if i < letters.count - 1 {
                line = line + Text(" → ").foregroundStyle(Safari.subtitle)
            }
        }
        return line
            .font(.system(size: 13.5 * k, weight: .semibold, design: .rounded))
            .opacity(finished ? 0 : 1)
            .accessibilityLabel("Say each letter sound: \(letters.joined(separator: ", "))")
    }

    // MARK: Sentence card

    private func sentenceCard(k: CGFloat) -> some View {
        VStack(spacing: 20 * k) {
            Text("READ THE SENTENCE")
                .font(.system(size: 12 * k, weight: .semibold, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(Safari.label)

            // minSpacing sized so the design's 4 + 5 word rows come out at full width.
            JustifiedFlow(rowSpacing: 30 * k, minSpacing: 62 * k, maxSpacing: 150 * k) {
                ForEach(Array(words.enumerated()), id: \.offset) { i, w in
                    if i == index && !finished {
                        GlowingWord(text: w.uppercased(), heard: listener.heard, k: k,
                                    badge: "CURRENT WORD \(i + 1)/\(words.count)",
                                    mark: mark, misses: misses)
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                    } else {
                        Text(w)
                            .font(.system(size: 26 * k, weight: .semibold, design: .rounded))
                            .foregroundStyle(i < index || finished ? Safari.title : Safari.mutedWord)
                            .padding(.vertical, 6 * k)
                            .overlay(alignment: .topTrailing) {
                                if let right = results[i] {
                                    Image(systemName: right ? "checkmark.circle.fill" : "xmark.circle.fill")
                                        .font(.system(size: 14 * k))
                                        .foregroundStyle(right ? Safari.green : Safari.red)
                                        .offset(x: 12 * k, y: -2 * k)
                                        .transition(.scale.combined(with: .opacity))
                                }
                            }
                    }
                }
            }
            .padding(.bottom, 6 * k)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Sentence: \(words.joined(separator: " ")). Current word: \(finished ? "none" : word)")
        }
        .padding(.top, 22 * k)
        .padding(.bottom, 28 * k)
        .padding(.horizontal, 40 * k)
        .frame(maxWidth: 725 * k)
        .background(card(radius: 28 * k))
    }

    // MARK: Mic card

    private func micCard(k: CGFloat) -> some View {
        let listening = listener.phase == .listening
        let spelled = letters.joined(separator: ", ")
        let title: String
        let subtitle: String
        switch (listener.phase, mark) {
        case (_, .right?):
            title = "Great job!"
            subtitle = "That's right!"
        case (_, .wrong?):
            title = "Not quite!"
            subtitle = index >= words.count - 1 ? "Good try!" : "Let's try the next word"
        case (.unavailable(let message), nil):
            title = "Mic is resting"
            subtitle = message
        case (.listening, nil):
            title = "Listening…"
            subtitle = "Say \(spelled)"
        case (.idle, nil):
            if finished {
                let right = results.values.filter { $0 }.count
                title = right == words.count ? "Amazing reading!" : "Great effort!"
                subtitle = "You read \(right) of \(words.count) words. Tap to read again"
            } else if modelPlaying {
                title = "Listen…"
                subtitle = "\(word.filter(\.isLetter).lowercased()): \(spelled)"
            } else {
                title = "Your turn!"
                subtitle = "Tap the mic and say \(spelled)"
            }
        }

        return HStack(spacing: 16 * k) {
            VStack(spacing: 6 * k) {
                Text(title)
                    .font(.system(size: 19 * k, weight: .bold, design: .rounded))
                    .foregroundStyle(Safari.title)
                Text(subtitle)
                    .font(.system(size: 13 * k, weight: .semibold, design: .rounded))
                    .foregroundStyle(Safari.subtitle)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentTransition(.opacity)
            .accessibilityElement(children: .combine)

            MicButton(listening: listening, finished: finished, k: k, action: micTapped)
        }
        .padding(.leading, 28 * k)
        .padding(.trailing, 38 * k)
        .padding(.vertical, 20 * k)
        .frame(maxWidth: 427 * k, minHeight: 120 * k)
        .background(card(radius: 24 * k))
        .animation(.easeInOut(duration: 0.25), value: listener.phase)
        .animation(.easeInOut(duration: 0.25), value: modelPlaying)
    }

    private func mascot(k: CGFloat) -> some View {
        let s = 0.72 * k
        return ZStack(alignment: .topLeading) {
            CatMascot(happy: cheer, sad: sad)
                .scaleEffect(s, anchor: .topLeading)
            Circle()
                .fill(Safari.mint)
                .frame(width: 12 * k, height: 12 * k)
                .offset(x: -2 * k, y: 18 * k)
        }
        .frame(width: 146 * s, height: 272 * s, alignment: .topLeading)
        .padding(.trailing, 2)
        .allowsHitTesting(false)
    }

    private func card(radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(.white)
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Safari.cardLine, lineWidth: 1.5))
            .shadow(color: Safari.title.opacity(0.04), radius: 12, y: 6)
    }

    // MARK: Actions

    /// The music button replays the model (word, then letters) and listens again.
    private func playModel() {
        guard !finished else { return }
        presentWord(after: 0)
    }

    /// One turn: the voice says the whole word, then each letter; then the mic opens for the child.
    private func presentWord(after delay: Double) {
        flow?.cancel()
        listener.reset()
        let current = word
        let names = LetterListener.letters(of: current).compactMap { LetterSound.names[$0] }.joined(separator: ", ")
        flow = Task {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            modelPlaying = true
            await LetterSound.shared.speak("\(current.filter(\.isLetter).lowercased()). \(names).")
            modelPlaying = false
            guard !Task.isCancelled else { return }
            try? await Task.sleep(for: .seconds(0.3))
            guard !Task.isCancelled else { return }
            listen()
        }
    }

    private func listen() {
        let current = word
        Task { await listener.start(word: current) { handle($0) } }
    }

    private func micTapped() {
        if finished {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                finished = false
                index = 0
                results = [:]
            }
            presentWord(after: 0.4)
            return
        }
        guard mark == nil else { return }
        if listener.phase == .listening {
            listener.stop()
            return
        }
        // Tapping during the model skips straight to the child's turn.
        flow?.cancel()
        modelPlaying = false
        LetterSound.shared.stop()
        listen()
    }

    private func handle(_ success: Bool) {
        flow?.cancel()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { mark = success ? .right : .wrong }
        if success {
            cheer += 1
        } else {
            sad += 1
            misses += 1
        }
        AccessibilityNotification.Announcement(success ? "Correct!" : "Not quite. Listen again.").post()

        flow = Task {
            try? await Task.sleep(for: .seconds(success ? 1.1 : 1.6))
            guard !Task.isCancelled else { return }
            listener.reset()
            // Right or wrong (including no answer in time), the word is scored and we move on.
            withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) {
                mark = nil
                results[index] = success
                if index >= words.count - 1 { finished = true } else { index += 1 }
            }
            if !finished { presentWord(after: 0.5) }
        }
    }
}

// MARK: - Glowing word tile

private struct GlowingWord: View {
    let text: String
    let heard: Int
    let k: CGFloat
    let badge: String
    let mark: SoundSafariView.Mark?
    let misses: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var line: Color {
        switch mark {
        case .right?: Safari.green
        case .wrong?: Safari.red
        case nil: Safari.tileLine
        }
    }

    var body: some View {
        // Letters light up gold as they are said; punctuation never counts.
        let chars = Array(text)
        var letterIndex = 0
        let styled: [(String, Bool)] = chars.map { c in
            guard c.isLetter else { return (String(c), false) }
            defer { letterIndex += 1 }
            return (String(c), letterIndex < heard)
        }

        HStack(spacing: 0) {
            ForEach(Array(styled.enumerated()), id: \.offset) { _, item in
                Text(item.0)
                    .foregroundStyle(item.1 ? Safari.gold : Safari.tileInk)
                    .scaleEffect(item.1 ? 1.12 : 1)
                    .animation(.spring(response: 0.3, dampingFraction: 0.45), value: item.1)
            }
        }
        .font(.system(size: 38 * k, weight: .semibold, design: .rounded))
        .padding(.horizontal, 42 * k)
        .padding(.vertical, 12 * k)
        .background {
            RoundedRectangle(cornerRadius: 18 * k, style: .continuous)
                .fill(LinearGradient(colors: [Safari.tileTop, Safari.tileBottom], startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 18 * k, style: .continuous).stroke(line, lineWidth: mark == nil ? 2.5 : 3.5))
                .shadow(color: Safari.tileShadow, radius: 0, y: 7 * k)
        }
        .phaseAnimator(reduceMotion ? [0.0] : [0.0, 1.0]) { view, glow in
            view.shadow(color: line.opacity(0.25 + 0.35 * glow), radius: 6 + 10 * glow)
        } animation: { _ in .easeInOut(duration: 1.2) }
        .overlay(alignment: .topTrailing) {
            if let mark {
                Image(systemName: mark == .right ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.system(size: 30 * k, weight: .bold))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, mark == .right ? Safari.green : Safari.red)
                    .background(Circle().fill(.white).padding(2))
                    .offset(x: 12 * k, y: -12 * k)
                    .transition(.scale(scale: 0.2).combined(with: .opacity))
                    .accessibilityLabel(mark == .right ? "Correct" : "Not quite")
            }
        }
        .keyframeAnimator(initialValue: CGFloat(0), trigger: misses) { view, x in
            view.offset(x: x)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(-12, duration: 0.07)
                LinearKeyframe(10, duration: 0.09)
                LinearKeyframe(-7, duration: 0.08)
                LinearKeyframe(4, duration: 0.08)
                SpringKeyframe(0, duration: 0.2)
            }
        }
        .overlay(alignment: .bottom) {
            Text(badge)
                .font(.system(size: 10.5 * k, weight: .bold, design: .rounded))
                .foregroundStyle(Safari.badgeInk)
                .padding(.horizontal, 14 * k)
                .padding(.vertical, 6 * k)
                .background(Capsule().fill(Safari.lilacSoft))
                .fixedSize()
                .offset(y: 36 * k)
        }
    }
}

// MARK: - Mic button

private struct MicButton: View {
    let listening: Bool
    let finished: Bool
    let k: CGFloat
    let action: () -> Void
    @State private var ripple = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            ZStack {
                if listening && !reduceMotion {
                    ForEach(0..<2, id: \.self) { i in
                        Circle()
                            .stroke(Safari.micOuter.opacity(0.5), lineWidth: 3)
                            .frame(width: 80 * k, height: 80 * k)
                            .scaleEffect(ripple ? 1.55 : 1)
                            .opacity(ripple ? 0 : 1)
                            .animation(.easeOut(duration: 1.3).repeatForever(autoreverses: false).delay(Double(i) * 0.65), value: ripple)
                    }
                }
                Circle().fill(Safari.micOuter).frame(width: 80 * k, height: 80 * k)
                Circle().fill(Safari.micInner).frame(width: 62 * k, height: 62 * k)
                Image(systemName: finished ? "arrow.counterclockwise" : listening ? "mic.fill" : "mic")
                    .font(.system(size: 30 * k, weight: .medium))
                    .foregroundStyle(.white)
                    .symbolEffect(.bounce, value: listening)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: 80 * k, height: 80 * k)
        }
        .buttonStyle(PopButtonStyle())
        .accessibilityLabel(finished ? "Read the sentence again" : listening ? "Stop listening" : "Start listening")
        .onChange(of: listening) { _, now in ripple = now }
    }
}

private struct PopButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

// MARK: - Background

private struct SafariBackground: View {
    let k: CGFloat

    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [Safari.bgTop, Safari.bgBottom], startPoint: .top, endPoint: .bottom)
            WaveHill(points: [0.20, 0.42, 0.33, 0.0, 0.05]).fill(Safari.hillBack).frame(height: 120 * k)
            WaveHill(points: [0.62, 0.30, 0.48, 0.60, 0.55]).fill(Safari.hillFront).frame(height: 120 * k)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// A soft hill: `points` are the top edge's heights (0 = top of the frame) at 5 evenly spaced x positions.
private struct WaveHill: Shape {
    let points: [CGFloat]

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let step = rect.width / CGFloat(points.count - 1)
        let pts = points.enumerated().map { CGPoint(x: CGFloat($0.offset) * step, y: rect.height * $0.element) }
        p.move(to: CGPoint(x: 0, y: rect.maxY))
        p.addLine(to: pts[0])
        for i in 1..<pts.count {
            let mid = CGPoint(x: (pts[i - 1].x + pts[i].x) / 2, y: (pts[i - 1].y + pts[i].y) / 2)
            p.addQuadCurve(to: mid, control: pts[i - 1])
        }
        p.addLine(to: pts[pts.count - 1])
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Justified word flow

/// Wraps words into rows and spreads each row across the width (capped, then centred),
/// matching the evenly spaced sentence in the design at any width.
private struct JustifiedFlow: Layout {
    let rowSpacing: CGFloat
    let minSpacing: CGFloat
    let maxSpacing: CGFloat

    private func rows(_ sizes: [CGSize], width: CGFloat) -> [[Int]] {
        var rows: [[Int]] = [[]]
        var x: CGFloat = 0
        for (i, s) in sizes.enumerated() {
            if !rows[rows.count - 1].isEmpty && x + minSpacing + s.width > width {
                rows.append([])
                x = 0
            }
            x += (rows[rows.count - 1].isEmpty ? 0 : minSpacing) + s.width
            rows[rows.count - 1].append(i)
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let width = proposal.width ?? sizes.reduce(0) { $0 + $1.width + minSpacing }
        let r = rows(sizes, width: width)
        let height = r.reduce(0) { $0 + ($1.map { sizes[$0].height }.max() ?? 0) } + rowSpacing * CGFloat(max(r.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        var y = bounds.minY
        for row in rows(sizes, width: bounds.width) {
            let used = row.reduce(0) { $0 + sizes[$1].width }
            let height = row.map { sizes[$0].height }.max() ?? 0
            let gap = row.count > 1 ? min(maxSpacing, (bounds.width - used) / CGFloat(row.count - 1)) : 0
            var x = bounds.minX + (bounds.width - used - gap * CGFloat(row.count - 1)) / 2
            for i in row {
                subviews[i].place(at: CGPoint(x: x, y: y + height / 2), anchor: .leading, proposal: .unspecified)
                x += sizes[i].width + gap
            }
            y += height + rowSpacing
        }
    }
}

// MARK: - Speech

/// Listens for the child spelling a word letter by letter, entirely on-device.
@MainActor
@Observable
final class LetterListener {
    enum Phase: Equatable { case idle, listening, unavailable(String) }

    private(set) var phase: Phase = .idle
    /// How many of the word's letters have been heard, in order.
    private(set) var heard = 0

    private var word = ""
    private var expected: [String] = []
    private var pipe: SpeechPipe?
    private var timeout: Task<Void, Never>?
    private var settle: Task<Void, Never>?      // judges the answer once the child pauses
    private var onFinish: ((Bool) -> Void)?

    nonisolated static func letters(of word: String) -> [String] {
        word.uppercased().filter(\.isLetter).map(String.init)
    }

    func start(word: String, onFinish: @escaping (Bool) -> Void) async {
        stop()
        self.word = word.lowercased().filter(\.isLetter)
        expected = Self.letters(of: word)
        heard = 0
        self.onFinish = onFinish

        #if targetEnvironment(simulator)
        // The Simulator has no on-device speech model: act out a reading so the flow can be tried.
        // Roughly one try in three "misses" the last letter, to show the red cross.
        phase = .listening
        let slips = Int.random(in: 0..<3) == 0
        timeout = Task {
            for _ in 0..<(slips ? expected.count - 1 : expected.count) {
                try? await Task.sleep(for: .seconds(0.7))
                guard !Task.isCancelled else { return }
                heard += 1
            }
            try? await Task.sleep(for: .seconds(slips ? 1.2 : 0.2))
            guard !Task.isCancelled else { return }
            finish(!slips)
        }
        #else
        guard await Self.authorize() else {
            phase = .unavailable("Ask a grown-up to allow the microphone and speech in Settings.")
            return
        }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US")),
              recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else {
            phase = .unavailable("Speech practice isn't available on this iPad yet.")
            return
        }
        do {
            let pipe = SpeechPipe()
            let hints = expected.compactMap { LetterSound.names[$0] } + [self.word]
            try pipe.start(recognizer: recognizer, hints: hints) { [weak self] text, failed in
                Task { @MainActor in self?.handle(text, failed: failed) }
            }
            self.pipe = pipe
        } catch {
            phase = .unavailable("The mic couldn't start. Tap to try again.")
            return
        }
        phase = .listening
        timeout = Task {
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled else { return }
            finish(false)
        }
        #endif
    }

    func stop() {
        timeout?.cancel()
        timeout = nil
        settle?.cancel()
        settle = nil
        pipe?.stop()
        pipe = nil
        onFinish = nil
        if phase == .listening { phase = .idle }
    }

    func reset() {
        stop()
        heard = 0
        phase = .idle
    }

    private func handle(_ text: String?, failed: Bool) {
        guard phase == .listening else { return }
        if let text {
            heard = max(heard, Self.matchCount(transcript: text, word: word, letters: expected))
            if heard == expected.count {
                finish(true)
                return
            }
            // The child said something that doesn't match (yet): if they stop talking, it's a miss.
            settle?.cancel()
            settle = Task {
                try? await Task.sleep(for: .seconds(1.8))
                guard !Task.isCancelled else { return }
                finish(false)
            }
        }
        if failed { finish(false) }
    }

    private func finish(_ success: Bool) {
        let callback = onFinish
        stop()
        phase = .idle
        callback?(success)
    }

    private nonisolated static func authorize() async -> Bool {
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    /// Ways a recogniser may write each spoken letter name.
    nonisolated static let spellings: [String: Set<String>] = [
        "A": ["a", "ay", "eh", "hey"], "B": ["b", "be", "bee"], "C": ["c", "see", "sea", "si"],
        "D": ["d", "dee", "de"], "E": ["e", "ee", "he"], "F": ["f", "ef", "eff"],
        "G": ["g", "gee", "jee", "ji"], "H": ["h", "aitch", "age", "each", "ach", "etch"],
        "I": ["i", "eye", "aye"], "J": ["j", "jay"], "K": ["k", "kay", "ok", "okay", "cay"],
        "L": ["l", "el", "elle", "ell"], "M": ["m", "em", "um"], "N": ["n", "en", "in"],
        "O": ["o", "oh", "owe"], "P": ["p", "pee", "pea", "pe"], "Q": ["q", "cue", "queue", "kyu"],
        "R": ["r", "are", "ar", "our"], "S": ["s", "ess", "es", "yes"], "T": ["t", "tee", "tea", "ti"],
        "U": ["u", "you", "yu"], "V": ["v", "vee", "we"], "W": ["w", "double", "doubleyou"],
        "X": ["x", "ex", "eggs"], "Y": ["y", "why", "wi"], "Z": ["z", "zee", "zed"],
    ]

    /// Letters of `letters` heard in order in `transcript`. Lenient for young readers:
    /// "T H E", "tee aitch ee", "TH E" and the whole word "the" all count.
    nonisolated static func matchCount(transcript: String, word: String, letters: [String]) -> Int {
        let tokens = transcript.lowercased().split { !$0.isLetter }.map(String.init)
        if tokens.contains(word) { return letters.count }
        var i = 0
        for token in tokens where i < letters.count {
            if spellings[letters[i]]?.contains(token) == true {
                i += 1
            } else if token.count > 1, token.count <= letters.count - i,
                      token.uppercased() == letters[i..<(i + token.count)].joined() {
                i += token.count   // letters run together, e.g. "th"
            }
        }
        return i
    }
}

/// Audio engine + recognition request. Touched from the audio thread (buffers) and the
/// main actor (start/stop), hence the unchecked Sendable; it holds no child data beyond the live stream.
private final class SpeechPipe: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let request = SFSpeechAudioBufferRecognitionRequest()
    private var task: SFSpeechRecognitionTask?

    func start(recognizer: SFSpeechRecognizer, hints: [String],
               onResult: @escaping @Sendable (String?, Bool) -> Void) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        request.requiresOnDeviceRecognition = true   // child data rule: the voice never leaves the iPad
        request.shouldReportPartialResults = true
        request.contextualStrings = hints

        let input = engine.inputNode
        let request = self.request
        input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { buffer, _ in
            request.append(buffer)
        }
        engine.prepare()
        try engine.start()

        task = recognizer.recognitionTask(with: request) { result, error in
            onResult(result?.bestTranscription.formattedString, error != nil || result?.isFinal == true)
        }
    }

    func stop() {
        task?.cancel()
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request.endAudio()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

// MARK: - Palette

private enum Safari {
    static let bgTop = Color(hex: 0xF7F4FE)
    static let bgBottom = Color(hex: 0xF0EBFD)
    static let hillBack = Color(hex: 0xDAD1F7)
    static let hillFront = Color(hex: 0xC8BAEF)
    static let title = Color(hex: 0x3F2C82)
    static let subtitle = Color(hex: 0x6E668A)
    static let label = Color(hex: 0x8E80BC)
    static let mutedWord = Color(hex: 0xA7A0BF)
    static let cardLine = Color(hex: 0xE8E1F8)
    static let lilacSoft = Color(hex: 0xEDE6FD)
    static let purpleInk = Color(hex: 0x6B4FBF)
    static let badgeInk = Color(hex: 0x6B5CA5)
    static let tileTop = Color(hex: 0xFFFDF7)
    static let tileBottom = Color(hex: 0xFCEFCB)
    static let tileLine = Color(hex: 0xEFC97A)
    static let tileShadow = Color(hex: 0xE5DEF6)
    static let tileInk = Color(hex: 0x4B3A8C)
    static let gold = Color(hex: 0xE08A1E)
    static let green = Color(hex: 0x4CB673)
    static let red = Color(hex: 0xE5484D)
    static let micOuter = Color(hex: 0x8E72D2)
    static let micInner = Color(hex: 0x9A7DDC)
    static let mint = Color(hex: 0xD1EFE0)
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: - Preview

#Preview(traits: .landscapeLeft) {
    SoundSafariView()
}
