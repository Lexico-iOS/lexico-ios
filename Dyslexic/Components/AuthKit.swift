// Shared look and controls for the sign-in screens (01 Sign In, 02 Create Account, 03 Who's Using?).
// Taken from the LexicoAuth design code. Used by App/AppFlow.swift.
//
// Dyslexia-friendly choices: rounded sans-serif, large text with extra letter and line spacing,
// warm off-white backgrounds (less glare than pure white), no italics, no all-caps, left-aligned text,
// short plain sentences, icons next to every label, every message can be heard, big tap targets (56pt+).

import SwiftUI

// MARK: - Theme

enum LX {
    static let sage      = Color(hex: 0xE6EEDD)
    static let sageDeep  = Color(hex: 0xD3E2C6)
    static let sun       = Color(hex: 0xF6EAC2)
    static let paper     = Color(hex: 0xFBF8F1)   // warm off-white page
    static let card      = Color(hex: 0xFFFDF8)
    static let ink       = Color(hex: 0x2C362D)   // dark green-grey, softer than black
    static let inkSoft   = Color(hex: 0x5C6459)
    static let hint      = Color(hex: 0x8A8F86)
    static let line      = Color(hex: 0xE4DCCA)
    static let lineDeep  = Color(hex: 0xD8CDB5)
    static let green     = Color(hex: 0x4E8A3B)   // white text on it passes contrast for large text
    static let greenDeep = Color(hex: 0x386A28)
    static let greenTint = Color(hex: 0xE3F0D8)
    static let blue      = Color(hex: 0x3E6E9E)
    static let blueSoft  = Color(hex: 0x86AEDD)
    static let blueTint  = Color(hex: 0xE2ECF8)
    static let error     = Color(hex: 0xAE3F2C)
    static let errorTint = Color(hex: 0xFBEAE5)

    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

extension String {
    var lxTrimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

enum LXValidate {
    static func isEmail(_ value: String) -> Bool {
        let text = value.lxTrimmed
        guard !text.contains(" "), text.filter({ $0 == "@" }).count == 1,
              let at = text.firstIndex(of: "@"), at != text.startIndex else { return false }
        let domain = text[text.index(after: at)...]
        return domain.contains(".") && !domain.hasPrefix(".") && !domain.hasSuffix(".")
    }
}

/// Who is signed in (kept in memory only for now).
@MainActor @Observable
final class LXAuthModel {
    var parentName = ""
    var email = ""

    func signOut() {
        parentName = ""
        email = ""
    }
}

// MARK: - Read aloud

/// Reads text aloud with the app's own voice (Services/SpeechService.swift), so these screens
/// sound the same as the rest of the app.
@MainActor
enum LXSpeaker {
    static func say(_ text: String) { SpeechService.shared.say(text) }
    static func stop() { SpeechService.shared.stop() }
}

// MARK: - Layout pieces

/// Mascot panel on the left (or on top in portrait) and the form on the right.
/// `bubble`: what the mascot says (shown in a speech bubble and read aloud once).
/// Nil = no bubble and no voice, just the mascot (01 Sign In).
struct LXSplitLayout<Content: View>: View {
    var bubble: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > geo.size.height * 1.05
            if wide {
                HStack(spacing: 0) {
                    LXMascotPanel(text: bubble, compact: false)
                        .frame(width: geo.size.width * 0.38)
                    formColumn(height: geo.size.height,
                               shape: UnevenRoundedRectangle(topLeadingRadius: 40, bottomLeadingRadius: 40, style: .continuous))
                }
            } else {
                let top = min(300, geo.size.height * 0.28)
                VStack(spacing: 0) {
                    LXMascotPanel(text: bubble, compact: true)
                        .frame(height: top)
                    formColumn(height: geo.size.height - top,
                               shape: UnevenRoundedRectangle(topLeadingRadius: 40, topTrailingRadius: 40, style: .continuous))
                }
            }
        }
        // Flush with the top and bottom of the screen: no gap above the form card.
        // Only .container, so the form still moves up above the keyboard.
        .ignoresSafeArea(.container)
        .background(LX.sage.ignoresSafeArea())
        .onDisappear { LXSpeaker.stop() }
    }

    private func formColumn(height: CGFloat, shape: UnevenRoundedRectangle) -> some View {
        ScrollView {
            content
                .frame(maxWidth: 540)
                .padding(.horizontal, 44)
                .padding(.vertical, 44)
                .frame(maxWidth: .infinity, minHeight: height)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .background(LX.paper)
        .clipShape(shape)
    }
}

struct LXMascotPanel: View {
    /// Nil = no speech bubble and nothing is read aloud.
    let text: String?
    var compact: Bool

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                Circle()
                    .fill(LX.sun)
                    .frame(width: w * (compact ? 0.22 : 0.5))
                    .position(x: w * 0.84, y: h * (compact ? 0.3 : 0.2))
                Ellipse()
                    .fill(LX.sageDeep)
                    .frame(width: w * 1.7, height: h * (compact ? 0.7 : 0.5))
                    .position(x: w * 0.4, y: h * 1.05)

                if compact {
                    HStack(alignment: .bottom, spacing: 12) {
                        LXCharacterImage().frame(height: h * 0.86)
                        if let text {
                            LXSpeechBubble(text: text, tail: .left)
                                .frame(maxWidth: 460)
                                .padding(.bottom, h * 0.3)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 32)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                } else {
                    // The boy is drawn from the waist up, so he stands on the bottom edge of the panel
                    // with the bubble (if any) just above his head.
                    VStack(alignment: .leading, spacing: 10) {
                        Spacer(minLength: 0)
                        if let text {
                            LXSpeechBubble(text: text, tail: .bottom)
                                .padding(.horizontal, 28)
                        }
                        LXCharacterImage()
                            .frame(height: min(h * 0.5, 440))
                            .padding(.leading, 40)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
            }
        }
        .clipped()
        .background(LX.sage)
        .task {
            guard let text else { return }
            try? await Task.sleep(for: .milliseconds(600))
            LXSpeaker.say(text)
        }
    }
}

/// The app's animated boy (Components/Mascot.swift): he breathes, blinks and waves by himself.
struct LXCharacterImage: View {
    var body: some View {
        Mascot(.boy)
            .accessibilityHidden(true)
    }
}

struct LXSpeechBubble: View {
    let text: String
    var tail: LXBubbleShape.Tail = .bottom

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Text(text)
                .font(LX.font(24, .semibold))
                .foregroundStyle(LX.ink)
                .tracking(0.5)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            LXSpeakerButton(text: text)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 22)
        .padding(.bottom, tail == .bottom ? LXBubbleShape.tailSize : 0)
        .padding(.leading, tail == .left ? LXBubbleShape.tailSize : 0)
        .background {
            LXBubbleShape(tail: tail)
                .fill(LX.card)
                .shadow(color: .black.opacity(0.06), radius: 12, y: 5)
        }
        .overlay { LXBubbleShape(tail: tail).stroke(LX.line, lineWidth: 2) }
    }
}

/// Rounded speech bubble with one tail, drawn as a single outline (no seam where the tail joins).
struct LXBubbleShape: Shape {
    nonisolated enum Tail { case bottom, left }
    var tail: Tail
    nonisolated static let tailSize: CGFloat = 18

    nonisolated func path(in rect: CGRect) -> Path {
        let t = Self.tailSize
        var b = rect
        switch tail {
        case .bottom: b.size.height -= t
        case .left:   b.origin.x += t; b.size.width -= t
        }
        let r = min(28, b.height / 2, b.width / 2)
        var p = Path()
        p.move(to: CGPoint(x: b.minX + r, y: b.minY))
        p.addArc(tangent1End: CGPoint(x: b.maxX, y: b.minY), tangent2End: CGPoint(x: b.maxX, y: b.maxY), radius: r)
        p.addArc(tangent1End: CGPoint(x: b.maxX, y: b.maxY), tangent2End: CGPoint(x: b.minX, y: b.maxY), radius: r)
        if tail == .bottom {
            let x0 = b.minX + r + 30
            p.addLine(to: CGPoint(x: x0 + 30, y: b.maxY))
            p.addLine(to: CGPoint(x: x0 + 2, y: rect.maxY))
            p.addLine(to: CGPoint(x: x0, y: b.maxY))
        }
        p.addArc(tangent1End: CGPoint(x: b.minX, y: b.maxY), tangent2End: CGPoint(x: b.minX, y: b.minY), radius: r)
        if tail == .left {
            let low = b.maxY - r - 4
            let high = max(b.minY + r, low - 28)
            p.addLine(to: CGPoint(x: b.minX, y: low))
            p.addLine(to: CGPoint(x: rect.minX, y: low + 6))
            p.addLine(to: CGPoint(x: b.minX, y: high))
        }
        p.addArc(tangent1End: CGPoint(x: b.minX, y: b.minY), tangent2End: CGPoint(x: b.maxX, y: b.minY), radius: r)
        p.closeSubpath()
        return p
    }
}

struct LXTitle: View {
    let title: String
    let subtitle: String
    var titleSize: CGFloat = 44
    var subtitleSize: CGFloat = 21

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(LX.font(titleSize, .bold))
                .foregroundStyle(LX.ink)
                .tracking(0.3)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(LX.font(subtitleSize))
                .foregroundStyle(LX.inkSoft)
                .tracking(0.4)
                .lineSpacing(4)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// A back button with a word on it: "‹ Sign in", "‹ Sign out", "‹ Who's using?".
struct LXBackLink: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: "chevron.left")
                .font(LX.font(19, .semibold))
                .foregroundStyle(LX.inkSoft)
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
                .background(Capsule().fill(LX.card))
                .overlay(Capsule().strokeBorder(LX.line, lineWidth: 2))
        }
        .buttonStyle(LXPressStyle())
        .accessibilityLabel("Back: \(title)")
    }
}

// MARK: - Controls

enum LXFieldKind: Equatable {
    case name, email, username, password(isNew: Bool)
}

struct LXTextField<F: Hashable>: View {
    let label: String
    let icon: String
    let prompt: String
    @Binding var text: String
    var kind: LXFieldKind
    var error: String?
    var focus: FocusState<F?>.Binding
    let id: F

    @State private var reveal = false

    private var isFocused: Bool { focus.wrappedValue == id }
    private var isPassword: Bool { if case .password = kind { return true } else { return false } }

    private var borderColor: Color {
        if error != nil { return LX.error }
        return isFocused ? LX.green : LX.line
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(error != nil ? LX.error : (isFocused ? LX.green : LX.inkSoft))
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 4) {
                    Text(label)
                        .font(LX.font(16, .semibold))
                        .foregroundStyle(LX.inkSoft)
                        .tracking(0.4)
                    input
                        .font(LX.font(22, .medium))
                        .foregroundStyle(LX.ink)
                        .tracking(0.8)
                        .focused(focus, equals: id)
                }
                if isPassword {
                    Button { reveal.toggle() } label: {
                        Image(systemName: reveal ? "eye.slash" : "eye")
                            .font(.system(size: 21, weight: .semibold))
                            .foregroundStyle(LX.inkSoft)
                            .frame(width: 52, height: 52)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(reveal ? "Hide password" : "Show password")
                }
            }
            .padding(.leading, 20)
            .padding(.trailing, isPassword ? 8 : 20)
            .frame(minHeight: 86)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(error != nil ? LX.errorTint.opacity(0.45) : LX.card))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(borderColor, lineWidth: isFocused || error != nil ? 2.5 : 2))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .onTapGesture { focus.wrappedValue = id }
            .animation(.easeOut(duration: 0.15), value: isFocused)

            if let error {
                LXErrorText(text: error)
                    .padding(.leading, 8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    @ViewBuilder
    private var input: some View {
        let promptText = Text(prompt).foregroundStyle(LX.hint)
        switch kind {
        case .name:
            TextField(label, text: $text, prompt: promptText)
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
        case .email:
            TextField(label, text: $text, prompt: promptText)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .username:
            TextField(label, text: $text, prompt: promptText)
                .textContentType(.username)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .password(let isNew):
            Group {
                if reveal {
                    TextField(label, text: $text, prompt: promptText)
                } else {
                    SecureField(label, text: $text, prompt: promptText)
                }
            }
            .textContentType(isNew ? .newPassword : .password)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        }
    }
}

struct LXErrorText: View {
    let text: String
    var body: some View {
        Label(text, systemImage: "exclamationmark.circle.fill")
            .font(LX.font(17, .semibold))
            .foregroundStyle(LX.error)
            .tracking(0.3)
    }
}

struct LXRuleRow: View {
    let text: String
    let met: Bool
    var body: some View {
        Label(text, systemImage: met ? "checkmark.circle.fill" : "circle")
            .font(LX.font(17, .medium))
            .foregroundStyle(met ? LX.green : LX.inkSoft)
            .tracking(0.3)
            .padding(.leading, 8)
            .contentTransition(.symbolEffect(.replace))
            .animation(.snappy, value: met)
    }
}

struct LXCheckbox: View {
    @Binding var isOn: Bool
    var hasError = false

    var body: some View {
        Button { isOn.toggle() } label: {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(isOn ? LX.green : LX.card)
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(isOn ? LX.green : (hasError ? LX.error : LX.lineDeep), lineWidth: 2.5))
                .overlay(Image(systemName: "checkmark")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundStyle(.white)
                    .scaleEffect(isOn ? 1 : 0.4)
                    .opacity(isOn ? 1 : 0))
                .frame(width: 38, height: 38)
                .frame(width: 56, height: 56)
                .contentShape(Rectangle())
        }
        .buttonStyle(LXPressStyle())
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isOn)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityLabel("I'm a parent or guardian and I agree")
        .accessibilityValue(isOn ? "Ticked" : "Not ticked")
    }
}

struct LXSpeakerButton: View {
    let text: String
    var size: CGFloat = 56
    @State private var tick = 0

    var body: some View {
        Button {
            tick += 1
            LXSpeaker.say(text)
        } label: {
            Image(systemName: "speaker.wave.2.fill")
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(LX.blue)
                .symbolEffect(.bounce, value: tick)
                .frame(width: size, height: size)
                .background(Circle().fill(LX.blueTint))
        }
        .buttonStyle(LXPressStyle())
        .accessibilityLabel("Read aloud")
    }
}

struct LXPrimaryButton: View {
    let title: String
    var isLoading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title).opacity(isLoading ? 0 : 1)
                if isLoading { ProgressView().tint(.white).controlSize(.large) }
            }
            .font(LX.font(24, .bold))
            .tracking(0.6)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 70)
        }
        .buttonStyle(LXChunkyStyle(fill: LX.green, edge: LX.greenDeep))
    }
}

enum LXSocialProvider { case apple, google }

struct LXSocialButton: View {
    let provider: LXSocialProvider
    var isLoading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if isLoading {
                    ProgressView()
                } else if provider == .apple {
                    Image(systemName: "apple.logo")
                        .font(.system(size: 24, weight: .semibold))
                } else {
                    // Placeholder mark. For release, use Google's official sign-in button asset.
                    Text("G")
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .frame(width: 30, height: 30)
                        .overlay(Circle().strokeBorder(LX.lineDeep, lineWidth: 2))
                }
                Text(provider == .apple ? "Apple" : "Google")
                    .font(LX.font(21, .semibold))
                    .tracking(0.4)
            }
            .foregroundStyle(LX.ink)
            .frame(maxWidth: .infinity, minHeight: 64)
        }
        .buttonStyle(LXChunkyStyle(fill: LX.card, edge: LX.line, border: LX.line, depth: 4))
        .accessibilityLabel(provider == .apple ? "Sign in with Apple" : "Sign in with Google")
    }
}

struct LXOrDivider: View {
    var body: some View {
        HStack(spacing: 16) {
            Rectangle().fill(LX.line).frame(height: 2)
            Text("or")
                .font(LX.font(18, .medium))
                .foregroundStyle(LX.inkSoft)
            Rectangle().fill(LX.line).frame(height: 2)
        }
        .accessibilityHidden(true)
    }
}

struct LXPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// A raised "toy" button that sinks when pressed.
struct LXChunkyStyle: ButtonStyle {
    var fill: Color
    var edge: Color
    var border: Color? = nil
    var radius: CGFloat = 22
    var depth: CGFloat = 6

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return configuration.label
            .background(shape.fill(fill))
            .overlay { if let border { shape.strokeBorder(border, lineWidth: 2) } }
            .offset(y: pressed ? depth : 0)
            .background(shape.fill(edge).offset(y: depth))
            .padding(.bottom, depth)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: pressed)
    }
}

// MARK: - Who's using cards

struct LXRoleCard<Art: View>: View {
    let title: String
    let subtitle: String
    let badge: String
    let action: () -> Void
    @ViewBuilder var art: Art

    var body: some View {
        Button(action: action) {
            VStack(spacing: 16) {
                art
                    .frame(height: 260)
                Text(title)
                    .font(LX.font(33, .bold))
                    .foregroundStyle(LX.ink)
                    .tracking(0.4)
                Text(subtitle)
                    .font(LX.font(20))
                    .foregroundStyle(LX.inkSoft)
                    .tracking(0.4)
                    .lineSpacing(5)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 32)
            .padding(.top, 40)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, minHeight: 470)
            .contentShape(Rectangle())
        }
        .buttonStyle(LXChunkyStyle(fill: LX.card, edge: LX.lineDeep, border: LX.line, radius: 36, depth: 8))
        .accessibilityLabel("\(title). \(subtitle)")
        .accessibilityHint(badge)
    }
}

/// Parent card art from Figma Frame 71: a bar chart in a rounded square on a pale blue circle.
struct LXParentArt: View {
    private let bars: [(CGFloat, Color)] = [(0.42, LX.blueSoft), (0.66, LX.blueSoft), (0.52, LX.blueSoft), (0.92, LX.green)]

    var body: some View {
        ZStack {
            Circle().fill(LX.blueTint).frame(width: 246, height: 246)
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(LX.card)
                .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(LX.blueSoft, lineWidth: 4))
                .frame(width: 174, height: 174)
            HStack(alignment: .bottom, spacing: 16) {
                ForEach(bars.indices, id: \.self) { i in
                    Capsule()
                        .fill(bars[i].1)
                        .frame(width: 22, height: 122 * bars[i].0)
                }
            }
            .frame(height: 122, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

/// Child card art from Figma Frame 71: the standing boy (asset "BoyMascot", the same picture as in Figma).
struct LXChildArt: View {
    var body: some View {
        Image("BoyMascot")
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
    }
}

// MARK: - Sheets

struct LXForgotPasswordSheet: View {
    var startEmail = ""

    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var sent = false
    @State private var sending = false
    @State private var showError = false
    @FocusState private var focus: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                Spacer()
                Button("Close") { dismiss() }
                    .font(LX.font(19, .semibold))
                    .frame(minHeight: 48)
            }
            if sent {
                Image(systemName: "envelope.badge.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(LX.green)
                LXTitle(title: "Check your email",
                        subtitle: "We sent a link to \(email.lxTrimmed). Open it to make a new password.")
                LXPrimaryButton(title: "Done") { dismiss() }
            } else {
                LXTitle(title: "Forgot password?", subtitle: "Type your email. We will send you a link.")
                LXTextField(label: "Email", icon: "envelope", prompt: "name@example.com",
                            text: $email, kind: .email,
                            error: showError ? "This email looks wrong. Try name@example.com" : nil,
                            focus: $focus, id: 0)
                    .submitLabel(.send)
                    .onSubmit(send)
                LXPrimaryButton(title: "Send link", isLoading: sending, action: send)
                    .disabled(sending)
            }
            Spacer(minLength: 0)
        }
        .padding(40)
        .background(LX.paper.ignoresSafeArea())
        .onAppear { email = startEmail }
        .presentationDetents([.large])
    }

    private func send() {
        withAnimation(.snappy) { showError = !LXValidate.isEmail(email) }
        guard !showError else { focus = 0; return }
        focus = nil
        sending = true
        Task {   // UI only: replace with your real "reset password" call.
            try? await Task.sleep(for: .milliseconds(800))
            sending = false
            withAnimation(.snappy) { sent = true }
        }
    }
}

struct LXTermsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Terms")
                        .font(LX.font(28, .bold))
                    Text("Paste your Terms of Use here.")
                        .font(LX.font(20))
                        .foregroundStyle(LX.inkSoft)
                    Text("Child Privacy Policy")
                        .font(LX.font(28, .bold))
                        .padding(.top, 12)
                    Text("Paste your Child Privacy Policy here: what you collect, why, who can see it, and how a parent can delete it.")
                        .font(LX.font(20))
                        .foregroundStyle(LX.inkSoft)
                        .lineSpacing(5)
                }
                .tracking(0.3)
                .foregroundStyle(LX.ink)
                .padding(36)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(LX.paper)
            .navigationTitle("Terms and Child Privacy Policy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

/// Grown-up check before the parent area: a sum written in words, so young children cannot guess it.
struct LXParentGate: View {
    var onPass: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var a = Int.random(in: 4...9)
    @State private var b = Int.random(in: 3...9)
    @State private var answer = ""
    @State private var wrong = false
    @FocusState private var focused: Bool

    private static let words = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Label("For grown-ups", systemImage: "lock.fill")
                    .font(LX.font(19, .semibold))
                    .foregroundStyle(LX.blue)
                Spacer()
                Button("Cancel") { dismiss() }
                    .font(LX.font(19, .semibold))
                    .frame(minHeight: 48)
            }
            LXTitle(title: "Quick check", subtitle: "To open the parent area, type the answer as a number.")
            Text("\(Self.words[a]) plus \(Self.words[b])")
                .font(LX.font(36, .bold))
                .foregroundStyle(LX.ink)
                .tracking(0.6)
            // Not .numberPad: on iPad that floats over the question. This keyboard stays at the bottom.
            TextField("Answer", text: $answer, prompt: Text("Answer").foregroundStyle(LX.hint))
                .keyboardType(.numbersAndPunctuation)
                .submitLabel(.done)
                .onSubmit(check)
                .font(LX.font(30, .bold))
                .tracking(2)
                .focused($focused)
                .padding(.horizontal, 22)
                .frame(height: 76)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(LX.card))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(wrong ? LX.error : (focused ? LX.green : LX.line), lineWidth: 2.5))
                .onChange(of: answer) { _, new in
                    answer = String(new.filter(\.isNumber).prefix(2))
                }
            if wrong {
                LXErrorText(text: "That's not right. Here is a new one.")
            }
            LXPrimaryButton(title: "Continue", action: check)
            Spacer(minLength: 0)
        }
        .padding(40)
        .background(LX.paper.ignoresSafeArea())
        .onAppear { focused = true }
        .presentationDetents([.large])
        .sensoryFeedback(.error, trigger: wrong) { _, new in new }
    }

    private func check() {
        if Int(answer) == a + b {
            onPass()
        } else {
            withAnimation(.snappy) { wrong = true }
            answer = ""
            a = Int.random(in: 4...9)
            b = Int.random(in: 3...9)
        }
    }
}
