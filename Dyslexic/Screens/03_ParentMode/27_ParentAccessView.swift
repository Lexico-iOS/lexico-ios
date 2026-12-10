import SwiftUI

struct ParentAccessView: View {
    var onExit: (() -> Void)? = nil
    var onBack: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.showScreens) private var showScreens
    @State private var code = ""
    @State private var checking = false
    @State private var failed = false
    @State private var shake = 0
    @State private var unlocked = false
    @State private var foxHop = false

    var body: some View {
        Group {
            if unlocked {
                ParentAreaView(onExit: exit)
                    .transition(.opacity)
            } else {
                login
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: unlocked)
        .toolbar(.hidden, for: .navigationBar)
    }

    private func exit() {
        if let onExit { onExit() } else { dismiss() }
    }

    private func viewScreens() {
        if let showScreens { showScreens() } else { exit() }
    }

    private var login: some View {
        GeometryReader { geo in
            let s = max(min(geo.size.width / 1366, geo.size.height / 1024), 0.6)
            ZStack {
                LinearGradient(colors: [Kid.pageTop, Kid.pageBottom], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                AnimatedWaveBackground()
                    .opacity(0.55)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)

                ScrollView {
                    HStack(alignment: .bottom, spacing: 30 * s) {
                        card(s)
                        Image("FoxMascot")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 360 * s)
                            .offset(y: foxHop ? -18 * s : 0)
                            .rotationEffect(.degrees(failed ? -4 : 0))
                            .animation(.spring(duration: 0.35, bounce: 0.5), value: foxHop)
                            .animation(.spring(duration: 0.3), value: failed)
                            .accessibilityHidden(true)
                    }
                    .padding(.leading, 230 * s)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 100 * s)
                    .padding(.bottom, 40 * s)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
            .overlay(alignment: .topLeading) {
                if let onBack {
                    KidBackButton(s: s, action: onBack)
                        .padding(.leading, 40 * s)
                        .padding(.top, 30 * s)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if showScreens != nil {
                    viewScreensButton(s)
                        .padding(.trailing, 32 * s)
                        .padding(.bottom, 28 * s)
                }
            }
        }
    }

    private func card(_ s: CGFloat) -> some View {
        VStack(spacing: 0) {
            Image(systemName: unlocked ? "lock.open.fill" : "lock.fill")
                .font(.system(size: TextSize.scaled(34 * s), weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 84 * s, height: 84 * s)
                .background(Circle().fill(LinearGradient(colors: [Kid.purpleLight, Kid.purple],
                                                         startPoint: .top, endPoint: .bottom)))
                .overlay(Circle().strokeBorder(.white, lineWidth: 4 * s))
                .shadow(color: Kid.purple.opacity(0.35), radius: 10 * s, y: 5 * s)
                .padding(.bottom, 14 * s)
                .accessibilityHidden(true)

            Text("Grown-ups only!")
                .font(.system(size: TextSize.scaled(38 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(Kid.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 6 * s)
            Text("Type the parent passcode to open Parent Mode.")
                .font(.system(size: TextSize.scaled(19 * s), weight: .medium, design: .rounded))
                .foregroundStyle(Kid.inkSoft)
                .multilineTextAlignment(.center)
                .padding(.bottom, 24 * s)

            passcodeDots(s)
                .modifier(Shake(amount: 10 * s, shakes: CGFloat(shake)))
                .animation(.default, value: shake)

            ZStack {
                if failed {
                    Label("Oops! That's not right. Try again.", systemImage: "exclamationmark.circle.fill")
                        .font(.system(size: TextSize.scaled(16 * s), weight: .bold, design: .rounded))
                        .foregroundStyle(Kid.red)
                        .padding(.horizontal, 18 * s)
                        .padding(.vertical, 8 * s)
                        .background(Capsule().fill(Kid.redSoft))
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(height: 58 * s)

            numberPad(s)
        }
        .padding(.horizontal, 40 * s)
        .padding(.vertical, 32 * s)
        .frame(width: 540 * s)
        .background(RoundedRectangle(cornerRadius: 40 * s, style: .continuous).fill(.white))
        .overlay(RoundedRectangle(cornerRadius: 40 * s, style: .continuous).strokeBorder(Kid.border, lineWidth: 3 * s))
        .shadow(color: Kid.purple.opacity(0.14), radius: 24 * s, y: 10 * s)
        .animation(.spring(duration: 0.3), value: failed)
    }

    private func passcodeDots(_ s: CGFloat) -> some View {
        HStack(spacing: 20 * s) {
            ForEach(0..<AuthService.passcodeLength, id: \.self) { i in
                let filled = i < code.count
                Circle()
                    .fill(filled ? (failed ? Kid.red : Kid.purple) : Kid.tile)
                    .overlay(Circle().strokeBorder(failed ? Kid.red : Kid.purpleBorder, lineWidth: 3 * s))
                    .frame(width: 28 * s, height: 28 * s)
                    .scaleEffect(filled ? 1.1 : 1)
            }
        }
        .animation(.spring(duration: 0.2), value: code.count)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Passcode")
        .accessibilityValue("\(code.count) of \(AuthService.passcodeLength) numbers typed")
    }

    private enum PadKey: Hashable { case digit(Int), delete, blank }

    private func numberPad(_ s: CGFloat) -> some View {
        let rows: [[PadKey]] = [
            [.digit(1), .digit(2), .digit(3)],
            [.digit(4), .digit(5), .digit(6)],
            [.digit(7), .digit(8), .digit(9)],
            [.blank, .digit(0), .delete],
        ]
        return VStack(spacing: 14 * s) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 14 * s) {
                    ForEach(row, id: \.self) { key in
                        padKey(key, s: s)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func padKey(_ key: PadKey, s: CGFloat) -> some View {
        let width = 112 * s
        let height = 76 * s
        switch key {
        case .blank:
            Color.clear.frame(width: width, height: height)
                .accessibilityHidden(true)
        case .digit(let number):
            Button { type(number) } label: {
                Text("\(number)")
                    .font(.system(size: TextSize.scaled(34 * s), weight: .heavy, design: .rounded))
                    .foregroundStyle(Kid.ink)
                    .frame(width: width, height: height)
                    .background(RoundedRectangle(cornerRadius: 22 * s, style: .continuous).fill(Kid.tile))
                    .overlay(RoundedRectangle(cornerRadius: 22 * s, style: .continuous)
                        .strokeBorder(Kid.border, lineWidth: 2.5 * s))
                    .shadow(color: Kid.purple.opacity(0.08), radius: 4 * s, y: 2 * s)
            }
            .buttonStyle(PadPress())
            .accessibilityLabel("\(number)")
            .accessibilityValue("\(code.count) of \(AuthService.passcodeLength) numbers typed")
        case .delete:
            Button(action: deleteLast) {
                Image(systemName: "delete.left.fill")
                    .font(.system(size: TextSize.scaled(28 * s), weight: .semibold))
                    .foregroundStyle(Kid.purpleText)
                    .frame(width: width, height: height)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PadPress())
            .disabled(code.isEmpty)
            .opacity(code.isEmpty ? 0.35 : 1)
            .accessibilityLabel("Delete")
        }
    }

    private func type(_ number: Int) {
        guard !checking, code.count < AuthService.passcodeLength else { return }
        failed = false
        code.append(String(number))
        if code.count == AuthService.passcodeLength { check() }
    }

    private func deleteLast() {
        guard !checking, !code.isEmpty else { return }
        code.removeLast()
        failed = false
    }

    private func check() {
        checking = true
        if AuthService.checkPasscode(code) {
            foxHop = true
            Task {
                try? await Task.sleep(for: .milliseconds(350))
                unlocked = true
            }
        } else {
            failed = true
            shake += 1
            Task {
                try? await Task.sleep(for: .milliseconds(450))
                code = ""
                checking = false
                AccessibilityNotification.Announcement("That's not right. Try again.").post()
            }
        }
    }

    private func viewScreensButton(_ s: CGFloat) -> some View {
        Button(action: viewScreens) {
            Label("View Screens", systemImage: "square.grid.2x2.fill")
                .font(.system(size: TextSize.scaled(20 * s), weight: .bold, design: .rounded))
                .foregroundStyle(Kid.purpleText)
                .padding(.horizontal, 24 * s)
                .frame(height: 56 * s)
                .background(Capsule().fill(.white))
                .overlay(Capsule().strokeBorder(Kid.purpleBorder, lineWidth: 2.5 * s))
                .shadow(color: Kid.purple.opacity(0.12), radius: 8 * s, y: 3 * s)
        }
        .buttonStyle(.plain)
    }
}

private struct PadPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(duration: 0.2, bounce: 0.5), value: configuration.isPressed)
    }
}

private enum Kid {
    static let pageTop = Color(hex: 0xF0ECFD)
    static let pageBottom = Color(hex: 0xE6E0FA)
    static let purple = Color(hex: 0x6D54B7)
    static let purpleLight = Color(hex: 0x9479D8)
    static let purpleText = Color(hex: 0x5B4A9E)
    static let purpleBorder = Color(hex: 0xB7A6E0)
    static let ink = Color(hex: 0x3E3266)
    static let inkSoft = Color(hex: 0x5A4E7A)
    static let tile = Color(hex: 0xFFFDF7)
    static let border = Color(hex: 0xD8CDEF)
    static let red = Color(hex: 0xC0504D)
    static let redSoft = Color(hex: 0xFDECEC)
}

private struct Shake: GeometryEffect {
    var amount: CGFloat
    var shakes: CGFloat
    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: amount * sin(shakes * .pi * 4), y: 0))
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { ParentAccessView() }
}
