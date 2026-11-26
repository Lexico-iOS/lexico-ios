import SwiftUI

/// The story a child sees after tapping PLAY on a letter level:
/// 1. meet the letter (big and little), 2–4. find it inside three picture words,
/// 5. sort big and little letter-apples off the tree into their baskets, then the cat cheers.
/// Letters are always spoken by name ("bee", "why"), never as phonics.
struct LetterStoryView: View {
    let letter: String                        // uppercase, e.g. "B"
    let onFinish: (_ mistakes: Int) -> Void
    let onClose: () -> Void

    @State private var page = 0
    @State private var ready = false          // this page's job is done, so Next is unlocked
    @State private var replay = 0
    @State private var mistakes = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var words: [StoryWord] { StoryWord.words(for: letter) }
    private var lastPage: Int { words.count + 1 }

    var body: some View {
        GeometryReader { geo in
            let k = min(max(min(geo.size.width / 1000, geo.size.height / 720), 0.7), 1.4)
            ZStack {
                StoryBackdrop()
                VStack(spacing: 0) {
                    topBar(k)
                    ZStack {
                        switch page {
                        case 0:
                            IntroPage(letter: letter, k: k, replay: replay, onReady: unlock)
                        case lastPage:
                            TreeGame(letter: letter, k: k, replay: replay, onMistake: { mistakes += 1 }, onDone: unlock)
                        default:
                            WordPage(letter: letter, word: words[page - 1], k: k, replay: replay,
                                     onMistake: { mistakes += 1 }, onFound: unlock)
                        }
                    }
                    .id(page)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .move(edge: .leading).combined(with: .opacity)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    bottomBar(k)
                }
                .padding(.horizontal, 24 * k)
                .padding(.vertical, 14 * k)
            }
        }
        .onDisappear(perform: Narration.cancel)
        .sensoryFeedback(.success, trigger: ready) { _, new in new }
    }

    private func unlock() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { ready = true }
    }

    private func go(to newPage: Int) {
        Narration.cancel()
        ready = false
        withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) { page = newPage }
    }

    // MARK: Bars

    private func topBar(_ k: CGFloat) -> some View {
        HStack {
            Button {
                Narration.cancel()
                onClose()
            } label: {
                Image(systemName: "xmark").font(.system(size: 22 * k, weight: .heavy))
            }
            .buttonStyle(RoundCandyStyle(size: 58 * k, top: .white, bottom: Story.cream, ink: Story.muted))
            .accessibilityLabel("Close story")

            Spacer()

            HStack(spacing: 10 * k) {
                ForEach(0...lastPage, id: \.self) { i in
                    Capsule()
                        .fill(i < page ? Story.green : i == page ? Story.coral : Color.white.opacity(0.85))
                        .frame(width: i == page ? 34 * k : 14 * k, height: 14 * k)
                        .overlay(Capsule().stroke(Story.ink.opacity(0.12), lineWidth: 1.5))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.7), value: page)
            .accessibilityElement()
            .accessibilityLabel("Page \(page + 1) of \(lastPage + 1)")

            Spacer()

            Button {
                Narration.cancel()
                replay += 1
            } label: {
                Image(systemName: "speaker.wave.2.fill").font(.system(size: 22 * k, weight: .heavy))
            }
            .buttonStyle(RoundCandyStyle(size: 58 * k, top: Color(hex: 0x9C7BE6), bottom: Color(hex: 0x6B47B8), ink: .white))
            .accessibilityLabel("Hear it again")
        }
    }

    private func bottomBar(_ k: CGFloat) -> some View {
        HStack {
            Button { go(to: page - 1) } label: {
                Image(systemName: "arrow.left").font(.system(size: 26 * k, weight: .heavy))
            }
            .buttonStyle(RoundCandyStyle(size: 70 * k, top: .white, bottom: Story.cream, ink: Story.ink))
            .opacity(page == 0 ? 0 : 1)
            .disabled(page == 0)
            .accessibilityLabel("Back")

            Spacer()

            Button {
                if page == lastPage {
                    Narration.cancel()
                    onFinish(mistakes)
                } else {
                    go(to: page + 1)
                }
            } label: {
                Group {
                    if page == lastPage {
                        Label("Done", systemImage: "checkmark").labelStyle(.titleAndIcon)
                            .font(.system(size: 26 * k, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 12 * k)
                    } else {
                        Image(systemName: "arrow.right").font(.system(size: 30 * k, weight: .heavy))
                    }
                }
            }
            .buttonStyle(RoundCandyStyle(size: 84 * k, top: ready ? Color(hex: 0x7DDB5C) : Color(hex: 0xD9D4E4),
                                         bottom: ready ? Color(hex: 0x3E9F33) : Color(hex: 0xB3ABC4), ink: .white,
                                         wide: page == lastPage))
            .disabled(!ready)
            .modifier(Pulse(active: ready && !reduceMotion))
            .accessibilityLabel(page == lastPage ? "Finish level" : "Next page")
            .accessibilityHint(ready ? "" : "Finish this page first")
        }
    }
}

// MARK: - Words

struct StoryWord {
    let word: String
    let emoji: String     // shortcut: emoji stand in for pictures; swap for Lexico illustrations when the art exists.

    static func words(for letter: String) -> [StoryWord] {
        let list = (table[letter] ?? table["A"]!).map { StoryWord(word: $0.0, emoji: $0.1) }
        assert(table[letter] == nil || list.allSatisfy { $0.word.contains(letter.lowercased()) }, "Every story word must contain its letter")
        return list
    }

    private static let table: [String: [(String, String)]] = [
        "A": [("apple", "🍎"), ("alligator", "🐊"), ("astronaut", "🧑‍🚀")],
        "B": [("ball", "🏀"), ("bee", "🐝"), ("banana", "🍌")],
        "C": [("cat", "🐱"), ("cake", "🍰"), ("car", "🚗")],
        "D": [("dog", "🐶"), ("duck", "🦆"), ("drum", "🥁")],
        "E": [("egg", "🥚"), ("elephant", "🐘"), ("envelope", "✉️")],
        "F": [("fish", "🐟"), ("frog", "🐸"), ("flower", "🌸")],
        "G": [("goat", "🐐"), ("grapes", "🍇"), ("gift", "🎁")],
        "H": [("hat", "🎩"), ("horse", "🐴"), ("house", "🏠")],
        "I": [("ice cream", "🍦"), ("insect", "🐞"), ("island", "🏝️")],
        "J": [("jam", "🍓"), ("jellyfish", "🪼"), ("juice", "🧃")],
        "K": [("kite", "🪁"), ("key", "🔑"), ("koala", "🐨")],
        "L": [("lion", "🦁"), ("leaf", "🍃"), ("lemon", "🍋")],
        "M": [("moon", "🌙"), ("monkey", "🐒"), ("milk", "🥛")],
        "N": [("nest", "🪺"), ("nose", "👃"), ("nut", "🥜")],
        "O": [("orange", "🍊"), ("owl", "🦉"), ("octopus", "🐙")],
        "P": [("pig", "🐷"), ("pizza", "🍕"), ("panda", "🐼")],
        "Q": [("queen", "👸"), ("question", "❓"), ("quiet", "🤫")],
        "R": [("rabbit", "🐰"), ("rainbow", "🌈"), ("rocket", "🚀")],
        "S": [("sun", "☀️"), ("snake", "🐍"), ("star", "⭐")],
        "T": [("tiger", "🐯"), ("tree", "🌳"), ("turtle", "🐢")],
        "U": [("umbrella", "☂️"), ("unicorn", "🦄"), ("up", "⬆️")],
        "V": [("van", "🚐"), ("violin", "🎻"), ("volcano", "🌋")],
        "W": [("whale", "🐳"), ("watermelon", "🍉"), ("worm", "🪱")],
        "X": [("fox", "🦊"), ("box", "📦"), ("x-ray", "🩻")],
        "Y": [("yo-yo", "🪀"), ("yarn", "🧶"), ("yellow", "💛")],
        "Z": [("zebra", "🦓"), ("zoo", "🦁"), ("zip", "🤐")],
    ]
}

// MARK: - Narration

/// One narration line at a time: turning a page or tapping bumps the generation, so an old page's
/// script stops after its current line instead of talking over the new page.
@MainActor
private enum Narration {
    static var generation = 0

    static func cancel() {
        generation += 1
        LetterSound.shared.stop()
    }

    /// Speaks `text` if `gen` is still current; returns false once the script should stop.
    static func line(_ text: String, _ gen: Int) async -> Bool {
        guard gen == generation, !Task.isCancelled else { return false }
        await LetterSound.shared.speak(text)
        return gen == generation && !Task.isCancelled
    }

    static func pause(_ seconds: Double, _ gen: Int) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return gen == generation && !Task.isCancelled
    }

    /// A tap interrupts the script and plays the letter's name.
    static func tap(_ letter: String) {
        cancel()
        LetterSound.shared.play(letter.uppercased())
    }

    static func tapSay(_ text: String) {
        cancel()
        LetterSound.shared.say(text)
    }
}

private func name(_ letter: String) -> String { LetterSound.names[letter.uppercased()] ?? letter }

// MARK: - Page 1: meet the letter

private struct IntroPage: View {
    let letter: String
    let k: CGFloat
    let replay: Int
    let onReady: () -> Void

    @State private var showBig = false
    @State private var showSmall = false
    @State private var bigHop = 0
    @State private var smallHop = 0
    @State private var sparkle = 0
    @State private var caption = ""

    var body: some View {
        VStack(spacing: 30 * k) {
            HStack(alignment: .bottom, spacing: 70 * k) {
                letterButton(letter, size: 300, show: showBig, hop: bigHop, label: "Big \(letter)") {
                    bigHop += 1
                    Narration.tapSay("big \(name(letter))")
                }
                letterButton(letter.lowercased(), size: 260, show: showSmall, hop: smallHop, label: "Little \(letter.lowercased())") {
                    smallHop += 1
                    Narration.tapSay("little \(name(letter))")
                }
            }
            .overlay { SparkleBurst(trigger: sparkle, radius: 220 * k) }

            Text(caption)
                .font(.system(size: 34 * k, weight: .heavy, design: .rounded))
                .foregroundStyle(Story.ink)
                .contentTransition(.opacity)
                .frame(height: 44 * k)
                .accessibilityHidden(caption.isEmpty)
        }
        .task(id: replay) { await script() }
    }

    private func letterButton(_ text: String, size: CGFloat, show: Bool, hop: Int, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            CandyLetter(text: text, size: size * k)
        }
        .buttonStyle(.plain)
        .scaleEffect(show ? 1 : 0.2)
        .opacity(show ? 1 : 0)
        .rotationEffect(.degrees(show ? 0 : -25))
        .keyframeAnimator(initialValue: CGFloat(0), trigger: hop) { view, y in
            view.offset(y: y)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-40 * k, duration: 0.18)
                CubicKeyframe(6 * k, duration: 0.16)
                SpringKeyframe(0, duration: 0.3)
            }
        }
        .accessibilityLabel(label)
        .accessibilityHint("Hear its name")
    }

    private func script() async {
        let gen = Narration.generation
        let n = name(letter)
        withAnimation(.spring(response: 0.55, dampingFraction: 0.55)) { showBig = true }
        sparkle += 1
        caption = "This is \(letter)"
        guard await Narration.line("This is the letter \(n).", gen) else { return }
        bigHop += 1
        guard await Narration.line("Big \(n).", gen) else { return }
        withAnimation(.spring(response: 0.55, dampingFraction: 0.55)) { showSmall = true }
        smallHop += 1
        caption = "Big \(letter) and little \(letter.lowercased())"
        guard await Narration.line("And little \(n).", gen) else { return }
        withAnimation { caption = "Tap them to hear!" }
        onReady()
    }
}

// MARK: - Pages 2–4: find the letter in a word

private struct WordPage: View {
    let letter: String
    let word: StoryWord
    let k: CGFloat
    let replay: Int
    let onMistake: () -> Void
    let onFound: () -> Void

    @State private var showPicture = false
    @State private var showBadge = false
    @State private var showTiles = false
    @State private var found: Set<Int> = []
    @State private var shakes: [Int: Int] = [:]
    @State private var wiggle = 0
    @State private var wave = 0
    @State private var sparkle = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var chars: [String] { word.word.map(String.init) }
    private var targets: Set<Int> { Set(chars.indices.filter { chars[$0] == letter.lowercased() }) }
    private var done: Bool { found == targets }

    var body: some View {
        VStack(spacing: 22 * k) {
            picture
            prompt
            tiles
        }
        .task(id: replay) { await script() }
    }

    private var picture: some View {
        Button {
            wiggle += 1
            Narration.tapSay(word.word)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 44 * k, style: .continuous)
                    .fill(LinearGradient(colors: [.white, Color(hex: 0xFFF3DC)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: Color(hex: 0xE7C98F), radius: 0, y: 9 * k)
                    .shadow(color: Story.ink.opacity(0.18), radius: 18 * k, y: 16 * k)
                Circle()
                    .fill(RadialGradient(colors: [Color(hex: 0xFFE7A8), Color(hex: 0xFFE7A8).opacity(0)], center: .center, startRadius: 0, endRadius: 150 * k))
                    .frame(width: 300 * k)
                Text(word.emoji)
                    .font(.system(size: 170 * k))
                    .keyframeAnimator(initialValue: Angle.zero, trigger: wiggle) { view, angle in
                        view.rotationEffect(angle)
                    } keyframes: { _ in
                        KeyframeTrack {
                            CubicKeyframe(.degrees(-12), duration: 0.1)
                            CubicKeyframe(.degrees(10), duration: 0.12)
                            CubicKeyframe(.degrees(-6), duration: 0.1)
                            SpringKeyframe(.zero, duration: 0.3)
                        }
                    }
            }
            .frame(width: 330 * k, height: 270 * k)
            .overlay(alignment: .topTrailing) {
                CandyLetter(text: letter.lowercased(), size: 96 * k)
                    .offset(x: 26 * k, y: -34 * k)
                    .scaleEffect(showBadge ? 1 : 0.1)
                    .opacity(showBadge ? 1 : 0)
                    .overlay { SparkleBurst(trigger: sparkle, radius: 80 * k) }
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(showPicture ? 1 : 0.6)
        .opacity(showPicture ? 1 : 0)
        .accessibilityLabel(word.word)
        .accessibilityHint("Hear the word")
    }

    private var prompt: some View {
        Group {
            if done {
                Text("Great! \(word.word.capitalized)!")
            } else {
                Text("Tap every \(Text(letter.lowercased()).foregroundStyle(Story.coral)) in the word")
            }
        }
        .font(.system(size: 32 * k, weight: .heavy, design: .rounded))
        .foregroundStyle(Story.ink)
        .opacity(showTiles ? 1 : 0)
        .contentTransition(.opacity)
        .animation(.easeInOut, value: done)
    }

    private var tiles: some View {
        HStack(spacing: 8 * k) {
            ForEach(chars.indices, id: \.self) { i in
                if chars[i] == " " || chars[i] == "-" {
                    Text(chars[i]).font(.system(size: 50 * k, weight: .heavy, design: .rounded))
                        .foregroundStyle(Story.muted).frame(width: 26 * k)
                } else {
                    tile(i)
                }
            }
        }
        .opacity(showTiles ? 1 : 0)
        .offset(y: showTiles ? 0 : 40 * k)
    }

    private func tile(_ i: Int) -> some View {
        let isFound = found.contains(i)
        return Button { tap(i) } label: {
            Text(chars[i])
                .font(.system(size: 54 * k, weight: .heavy, design: .rounded))
                .foregroundStyle(isFound ? .white : Story.ink)
                .frame(width: 66 * k, height: 86 * k)
                .background {
                    RoundedRectangle(cornerRadius: 18 * k, style: .continuous)
                        .fill(isFound ? LinearGradient(colors: [Color(hex: 0xFF8A7A), Story.coral], startPoint: .top, endPoint: .bottom)
                                      : LinearGradient(colors: [.white, Color(hex: 0xFFF8EC)], startPoint: .top, endPoint: .bottom))
                        .shadow(color: isFound ? Color(hex: 0xB8392F) : Color(hex: 0xE2D6C2), radius: 0, y: 6 * k)
                }
                .scaleEffect(isFound ? 1.08 : 1)
                .animation(.spring(response: 0.3, dampingFraction: 0.5), value: isFound)
        }
        .buttonStyle(.plain)
        .keyframeAnimator(initialValue: CGFloat(0), trigger: shakes[i, default: 0]) { view, x in
            view.offset(x: x)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(-10 * k, duration: 0.06); LinearKeyframe(10 * k, duration: 0.08)
                LinearKeyframe(-6 * k, duration: 0.07); LinearKeyframe(0, duration: 0.06)
            }
        }
        .keyframeAnimator(initialValue: CGFloat(0), trigger: wave) { view, y in
            view.offset(y: y)
        } keyframes: { _ in
            KeyframeTrack {
                // A zero-length keyframe yields NaN offsets (and a CALayer crash), so the first tile still waits 0.01s.
                LinearKeyframe(0, duration: reduceMotion ? 0.01 : 0.01 + Double(i) * 0.07)
                CubicKeyframe(-22 * k, duration: 0.15)
                SpringKeyframe(0, duration: 0.3)
            }
        }
        .accessibilityLabel(isFound ? "\(chars[i]), found" : chars[i])
    }

    private func tap(_ i: Int) {
        if targets.contains(i) {
            Narration.tap(chars[i])
            guard !found.contains(i) else { return }
            found.insert(i)
            sparkle += 1
            if done { finish() }
        } else {
            shakes[i, default: 0] += 1
            onMistake()
            Narration.tapSay("That's \(name(chars[i])). Find \(name(letter)).")
        }
    }

    private func finish() {
        Task {
            let gen = Narration.generation
            guard await Narration.pause(0.6, gen) else { onFound(); return }
            wave += 1
            wiggle += 1
            onFound()
            _ = await Narration.line("\(word.word)! Great job!", gen)
        }
    }

    private func script() async {
        let gen = Narration.generation
        withAnimation(.spring(response: 0.5, dampingFraction: 0.65)) { showPicture = true }
        guard await Narration.line(word.word, gen) else { return reveal() }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.5)) { showBadge = true }
        sparkle += 1
        guard await Narration.line("\(word.word) has the letter \(name(letter)).", gen) else { return reveal() }
        reveal()
        if done { return }
        _ = await Narration.line("Can you find \(name(letter))? Tap it!", gen)
    }

    private func reveal() {
        withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) {
            showPicture = true
            showBadge = true
            showTiles = true
        }
    }
}

// MARK: - Page 5: sort the tree

private struct TreeGame: View {
    let letter: String
    let k: CGFloat
    let replay: Int
    let onMistake: () -> Void
    let onDone: () -> Void

    private struct Piece: Identifiable {
        let id: Int
        let big: Bool
        let spot: CGPoint          // offset inside the canopy, in canopy radii
    }

    private let pieces: [Piece] = [
        (false, -0.62, -0.25), (true, -0.18, -0.62), (false, 0.28, -0.5), (true, 0.66, -0.12),
        (true, -0.6, 0.28), (false, -0.12, 0.05), (true, 0.22, 0.35), (false, 0.62, 0.42),
    ].enumerated().map { Piece(id: $0.offset, big: $0.element.0, spot: CGPoint(x: $0.element.1, y: $0.element.2)) }

    @State private var sorted: [Int: Int] = [:]    // piece id -> order it landed in its basket
    @State private var dragID: Int?
    @State private var drag: CGSize = .zero
    @State private var shakes: [Int: Int] = [:]
    @State private var cheer = 0
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var finished: Bool { sorted.count == pieces.count }

    var body: some View {
        GeometryReader { geo in
            let s = geo.size
            let canopyR = min(s.width * 0.22, s.height * 0.3)
            let canopy = CGPoint(x: s.width / 2, y: canopyR + 40 * k)
            let bigBasket = CGPoint(x: s.width * 0.2, y: s.height - 70 * k)
            let smallBasket = CGPoint(x: s.width * 0.8, y: s.height - 70 * k)

            ZStack {
                Text(finished ? "That was great!" : "Drag each letter to its basket")
                    .font(.system(size: 30 * k, weight: .heavy, design: .rounded))
                    .foregroundStyle(finished ? Color(hex: 0x6B47B8) : Story.ink)
                    .padding(.horizontal, 22 * k).padding(.vertical, 10 * k)
                    .background(Capsule().fill(.white.opacity(0.85)))
                    .contentTransition(.opacity)
                    .position(x: s.width / 2, y: 4 * k)
                    .animation(.easeInOut, value: finished)

                // Cat climbs out from behind the tree when the job is done.
                CatMascot(happy: cheer, sad: 0)
                    .frame(width: 146, height: 272)
                    .scaleEffect(0.75 * k)
                    .position(x: canopy.x + canopyR * 1.15, y: finished ? s.height - 12 * k - 102 * k : s.height + 160 * k)
                    .opacity(finished ? 1 : 0)
                    .animation(.spring(response: 0.6, dampingFraction: 0.6), value: finished)
                    .accessibilityHidden(true)

                trunk(canopy: canopy, r: canopyR, ground: s.height - 12 * k)
                Tree(canopyR: canopyR)
                    .position(canopy)
                    .accessibilityHidden(true)

                basket(big: true, at: bigBasket)
                basket(big: false, at: smallBasket)

                ForEach(pieces) { p in
                    let home = CGPoint(x: canopy.x + p.spot.x * canopyR, y: canopy.y + p.spot.y * canopyR)
                    piece(p, home: home, bigBasket: bigBasket, smallBasket: smallBasket)
                }

                if finished {
                    SparkleBurst(trigger: cheer, radius: 260 * k)
                        .position(x: canopy.x, y: canopy.y)
                }
            }
            .coordinateSpace(.named("tree"))
        }
        .opacity(shown ? 1 : 0)
        .task(id: replay) { await script() }
    }

    private func trunk(canopy: CGPoint, r: CGFloat, ground: CGFloat) -> some View {
        let top = canopy.y + r * 0.2, w = r * 0.13, bend = ground - (ground - top) * 0.3
        return Path { p in
            p.move(to: CGPoint(x: canopy.x - w, y: top))
            p.addQuadCurve(to: CGPoint(x: canopy.x - w * 2.4, y: ground), control: CGPoint(x: canopy.x - w * 0.8, y: bend))
            p.addLine(to: CGPoint(x: canopy.x + w * 2.4, y: ground))
            p.addQuadCurve(to: CGPoint(x: canopy.x + w, y: top), control: CGPoint(x: canopy.x + w * 0.8, y: bend))
            p.closeSubpath()
        }
        .fill(LinearGradient(colors: [Color(hex: 0xA86B3C), Color(hex: 0x7A4724)], startPoint: .leading, endPoint: .trailing))
        .accessibilityHidden(true)
    }

    private func basket(big: Bool, at p: CGPoint) -> some View {
        let count = sorted.keys.filter { id in pieces[id].big == big }.count
        return Basket(label: big ? letter : letter.lowercased(), fill: count, k: k)
            .position(p)
            .accessibilityElement()
            .accessibilityLabel("\(big ? "Big" : "Little") \(big ? letter : letter.lowercased()) basket, \(count) letters")
    }

    @ViewBuilder
    private func piece(_ p: Piece, home: CGPoint, bigBasket: CGPoint, smallBasket: CGPoint) -> some View {
        let text = p.big ? letter : letter.lowercased()
        let target = p.big ? bigBasket : smallBasket
        let order = sorted[p.id]
        let isDragging = dragID == p.id
        let place: CGPoint = if let order {
            CGPoint(x: target.x + (CGFloat(order % 4) - 1.5) * 34 * k, y: target.y - 30 * k - CGFloat(order / 4) * 14 * k)
        } else {
            CGPoint(x: home.x + (isDragging ? drag.width : 0), y: home.y + (isDragging ? drag.height : 0))
        }

        LetterApple(text: text, k: k)
            .scaleEffect(order != nil ? 0.62 : isDragging ? 1.18 : 1)
            .keyframeAnimator(initialValue: CGFloat(0), trigger: shakes[p.id, default: 0]) { view, x in
                view.offset(x: x)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(-12 * k, duration: 0.06); LinearKeyframe(12 * k, duration: 0.08)
                    LinearKeyframe(-6 * k, duration: 0.07); LinearKeyframe(0, duration: 0.06)
                }
            }
            .position(place)
            .zIndex(isDragging ? 10 : order != nil ? 1 : 2)
            .animation(isDragging ? nil : .spring(response: 0.5, dampingFraction: 0.68), value: place)
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("tree"))
                    .onChanged { g in
                        guard order == nil else { return }
                        if dragID != p.id { dragID = p.id }
                        drag = g.translation
                    }
                    .onEnded { g in
                        guard order == nil else { return }
                        let moved = hypot(g.translation.width, g.translation.height)
                        let dropped = CGPoint(x: home.x + g.translation.width, y: home.y + g.translation.height)
                        dragID = nil
                        drag = .zero
                        if moved < 12 {
                            Narration.tapSay("\(p.big ? "big" : "little") \(name(letter))")
                        } else if let toBig = basketHit(dropped, big: bigBasket, small: smallBasket) {
                            drop(p, toBig: toBig)
                        }
                    }
            )
            .allowsHitTesting(order == nil)
            .accessibilityLabel("\(p.big ? "Big" : "Little") \(text)")
            .accessibilityHidden(order != nil)
            .accessibilityAction(named: "Put in big \(letter) basket") { drop(p, toBig: true) }
            .accessibilityAction(named: "Put in little \(letter.lowercased()) basket") { drop(p, toBig: false) }
    }

    private func basketHit(_ point: CGPoint, big: CGPoint, small: CGPoint) -> Bool? {
        let reach = 130 * k
        if hypot(point.x - big.x, point.y - big.y) < reach { return true }
        if hypot(point.x - small.x, point.y - small.y) < reach { return false }
        return nil
    }

    private func drop(_ p: Piece, toBig: Bool) {
        guard sorted[p.id] == nil else { return }
        if toBig == p.big {
            let order = sorted.keys.filter { pieces[$0].big == p.big }.count
            withAnimation(.spring(response: 0.5, dampingFraction: 0.68)) { sorted[p.id] = order }
            if finished {
                cheer += 1
                onDone()
                Task {
                    let gen = Narration.generation
                    _ = await Narration.line("That was great! You sorted every \(name(letter))!", gen)
                }
            } else {
                Narration.tapSay(p.big ? "Big \(name(letter))!" : "Little \(name(letter))!")
            }
        } else {
            shakes[p.id, default: 0] += 1
            onMistake()
            Narration.tapSay("Oops! That one is \(p.big ? "big" : "little") \(name(letter)).")
        }
    }

    private func script() async {
        let gen = Narration.generation
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { shown = true }
        guard !finished else { return }
        guard await Narration.line("Help me sort the letters!", gen) else { return }
        guard await Narration.line("Big \(name(letter)) goes in this basket.", gen) else { return }
        _ = await Narration.line("Little \(name(letter)) goes in that one.", gen)
    }
}

// MARK: - Pieces

/// A chunky "3D" letter: glossy gradient face over a darker extruded edge.
private struct CandyLetter: View {
    let text: String
    let size: CGFloat

    var body: some View {
        let font = Font.system(size: size, weight: .black, design: .rounded)
        ZStack {
            Text(text).font(font).foregroundStyle(Color(hex: 0xA8261E)).offset(y: size * 0.035)
            Text(text).font(font)
                .foregroundStyle(LinearGradient(colors: [Color(hex: 0xFF8577), Story.coral, Color(hex: 0xD9372C)],
                                                startPoint: .top, endPoint: .bottom))
            Text(text).font(font)
                .foregroundStyle(LinearGradient(colors: [.white.opacity(0.3), .clear], startPoint: .top, endPoint: .center))
                .mask(Text(text).font(font))
                .blendMode(.screen)
        }
        .shadow(color: Story.ink.opacity(0.22), radius: size * 0.04, y: size * 0.06)
        .fixedSize()
    }
}

private struct LetterApple: View {
    let text: String
    let k: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [Color(hex: 0xFF7A6B), Color(hex: 0xE53B30), Color(hex: 0xB8261F)],
                                     center: UnitPoint(x: 0.35, y: 0.3), startRadius: 2 * k, endRadius: 46 * k))
                .frame(width: 78 * k, height: 74 * k)
                .shadow(color: Color(hex: 0x1F4D1A).opacity(0.3), radius: 4 * k, y: 4 * k)
            Ellipse().fill(.white.opacity(0.45)).frame(width: 18 * k, height: 10 * k).offset(x: -18 * k, y: -20 * k)
            Capsule().fill(Color(hex: 0x6B4423)).frame(width: 5 * k, height: 14 * k).offset(y: -41 * k)
            Ellipse().fill(Color(hex: 0x5CB648)).frame(width: 20 * k, height: 10 * k)
                .rotationEffect(.degrees(-25)).offset(x: 11 * k, y: -42 * k)
            Text(text)
                .font(.system(size: 44 * k, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: Color(hex: 0x8E1B15), radius: 0, y: 2 * k)
                .offset(y: 2 * k)
        }
        .frame(width: 84 * k, height: 96 * k)
        .contentShape(Circle())
    }
}

private struct Basket: View {
    let label: String
    let fill: Int
    let k: CGFloat

    var body: some View {
        ZStack(alignment: .top) {
            // Woven body: rows of darker stripes over a warm gradient.
            UnevenRoundedRectangle(topLeadingRadius: 10 * k, bottomLeadingRadius: 40 * k,
                                   bottomTrailingRadius: 40 * k, topTrailingRadius: 10 * k, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0xF3B861), Color(hex: 0xD08A35)], startPoint: .top, endPoint: .bottom))
                .overlay {
                    VStack(spacing: 12 * k) {
                        ForEach(0..<5, id: \.self) { _ in
                            Capsule().fill(Color(hex: 0xB8742A).opacity(0.5)).frame(height: 4 * k)
                        }
                    }
                    .padding(.horizontal, 16 * k).padding(.top, 18 * k)
                }
                .frame(width: 200 * k, height: 108 * k)
                .offset(y: 18 * k)
                .shadow(color: Color(hex: 0x2E5A20).opacity(0.3), radius: 6 * k, y: 8 * k)
            Capsule()
                .fill(LinearGradient(colors: [Color(hex: 0xF9CF85), Color(hex: 0xC98030)], startPoint: .top, endPoint: .bottom))
                .frame(width: 220 * k, height: 26 * k)
                .offset(y: 8 * k)

            Text(label)
                .font(.system(size: 50 * k, weight: .black, design: .rounded))
                .foregroundStyle(Story.coral)
                .frame(width: 74 * k, height: 70 * k)
                .background(RoundedRectangle(cornerRadius: 14 * k).fill(.white).shadow(color: Color(hex: 0xC98030), radius: 0, y: 4 * k))
                .offset(y: 46 * k)
                .scaleEffect(fill > 0 ? 1 : 0.96)
                .keyframeAnimator(initialValue: 1.0, trigger: fill) { view, s in
                    view.scaleEffect(s)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(1.2, duration: 0.14)
                        SpringKeyframe(1.0, duration: 0.35)
                    }
                }
        }
        .frame(width: 220 * k, height: 140 * k)
    }
}

private struct Tree: View {
    let canopyR: CGFloat

    var body: some View {
        let r = canopyR
        ZStack {
            ForEach(Array(blobs.enumerated()), id: \.offset) { _, b in
                Circle()
                    .fill(Color(hex: 0x2F8A2E))
                    .frame(width: b.2 * r * 2, height: b.2 * r * 2)
                    .offset(x: b.0 * r, y: b.1 * r + r * 0.06)
            }
            ForEach(Array(blobs.enumerated()), id: \.offset) { _, b in
                Circle()
                    .fill(RadialGradient(colors: [Color(hex: 0x6CCB4E), Color(hex: 0x3FA33A)],
                                         center: UnitPoint(x: 0.4, y: 0.3), startRadius: 0, endRadius: b.2 * r))
                    .frame(width: b.2 * r * 2, height: b.2 * r * 2)
                    .offset(x: b.0 * r, y: b.1 * r)
            }
        }
        .frame(width: r * 2.4, height: r * 2.4)
    }

    private var blobs: [(CGFloat, CGFloat, CGFloat)] {
        [(-0.55, 0.05, 0.5), (0.55, 0.05, 0.5), (-0.3, -0.42, 0.52), (0.3, -0.42, 0.52), (0, 0.2, 0.55), (0, -0.2, 0.6)]
    }
}

private struct SparkleBurst: View {
    let trigger: Int
    let radius: CGFloat
    @State private var fly = false

    var body: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { i in
                let a = Double(i) / 12 * 2 * .pi
                Image(systemName: i % 3 == 0 ? "star.fill" : "sparkle")
                    .font(.system(size: CGFloat(14 + (i % 3) * 8), weight: .bold))
                    .foregroundStyle([Color(hex: 0xFFC233), .white, Color(hex: 0xFF8577), Color(hex: 0x9C7BE6)][i % 4])
                    .offset(x: fly ? cos(a) * radius * (0.7 + Double(i % 3) * 0.15) : 0,
                            y: fly ? sin(a) * radius * (0.7 + Double(i % 3) * 0.15) : 0)
                    .scaleEffect(fly ? 1 : 0.2)
                    .opacity(fly ? 0 : 1)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) {
            fly = false
            withAnimation(.timingCurve(0.2, 0.7, 0.4, 1, duration: 0.9)) { fly = true }
        }
    }
}

// MARK: - Scenery & styles

private struct StoryBackdrop: View {
    @State private var drift = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                LinearGradient(colors: [Color(hex: 0x9FD8F7), Color(hex: 0xD6F0FB), Color(hex: 0xF2F9E9)], startPoint: .top, endPoint: .bottom)
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: "cloud.fill")
                        .font(.system(size: [90, 70, 110][i]))
                        .foregroundStyle(.white.opacity(0.9))
                        .position(x: w * [0.18, 0.62, 0.88][i] + (drift ? 40 : -40), y: h * [0.14, 0.08, 0.2][i])
                }
                Ellipse().fill(Color(hex: 0xA8DC7C)).frame(width: w * 1.3, height: h * 0.55).position(x: w * 0.3, y: h * 0.98)
                Ellipse().fill(Color(hex: 0x8FCF63)).frame(width: w * 1.2, height: h * 0.5).position(x: w * 0.85, y: h * 1.04)
                Rectangle().fill(Color(hex: 0x7FC456)).frame(height: h * 0.12).position(x: w / 2, y: h * 0.97)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) { drift = true }
        }
    }
}

private struct RoundCandyStyle: ButtonStyle {
    let size: CGFloat
    let top: Color
    let bottom: Color
    let ink: Color
    var wide = false

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .foregroundStyle(ink)
            .frame(minWidth: size, minHeight: size)
            .padding(.horizontal, wide ? size * 0.2 : 0)
            .background {
                Capsule()
                    .fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
                    .overlay(Capsule().stroke(.white.opacity(0.6), lineWidth: 2).padding(3))
                    .shadow(color: bottom.opacity(0.9), radius: 0, y: pressed ? 2 : size * 0.08)
                    .shadow(color: Story.ink.opacity(0.2), radius: 8, y: 8)
            }
            .offset(y: pressed ? size * 0.05 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: pressed)
    }
}

private struct Pulse: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        content.phaseAnimator(active ? [1.0, 1.1] : [1.0]) { view, s in
            view.scaleEffect(s)
        } animation: { _ in .easeInOut(duration: 0.6) }
    }
}

private enum Story {
    static let ink = Color(hex: 0x3F2A66)
    static let muted = Color(hex: 0x8A7FA3)
    static let coral = Color(hex: 0xEF4B3F)
    static let green = Color(hex: 0x5BC44A)
    static let cream = Color(hex: 0xEFE3CC)
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

#Preview(traits: .landscapeLeft) {
    LetterStoryView(letter: "A", onFinish: { _ in }, onClose: {})
}
