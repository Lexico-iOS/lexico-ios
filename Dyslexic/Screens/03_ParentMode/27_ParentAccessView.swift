// 27 · Parent Access
// Figma: Frame 110 (page "version 2"), restyled to match the child screens
// (lavender page with waves, chunky rounded card, green capsule button, the fox).
//
// A grown-up check before Parent Mode: user name + password (demo login: 123 / 123,
// see AuthService). The right login opens the parent area (Dashboard first).
// "View Screens" (bottom right, a development helper) goes back to the screen list.

import SwiftUI

struct ParentAccessView: View {
    /// Leaves the parent area ("Switch to Child Mode"). Defaults to closing this screen.
    var onExit: (() -> Void)? = nil
    /// Back from the login card (in the app: to "Who's using?"). Nil = no Back button.
    var onBack: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.showScreens) private var showScreens
    @State private var user = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var failed = false
    @State private var shake = 0
    @State private var unlocked = false
    @State private var foxHop = false
    @State private var sheet: ParentAccountSheet.Mode?
    @State private var notice: String?
    @FocusState private var focus: Field?

    private enum Field { case user, password }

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
        .sheet(item: $sheet) { mode in
            ParentAccountSheet(mode: mode) { savedUser, message in
                user = savedUser
                password = ""
                failed = false
                notice = message
                focus = .password
            }
        }
    }

    private func exit() {
        if let onExit { onExit() } else { dismiss() }
    }

    private func viewScreens() {
        if let showScreens { showScreens() } else { exit() }
    }

    // MARK: - Login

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
                    .padding(.leading, 230 * s)   // keeps the card centred with the fox beside it
                    .frame(maxWidth: .infinity)
                    // Move up while typing so the keyboard doesn't cover the button.
                    .padding(.top, focus == nil ? 130 * s : 24 * s)
                    .padding(.bottom, 40 * s)
                    .animation(.easeInOut(duration: 0.25), value: focus)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            // Back to "Who's using?" (the app's sign-in flow sets onBack).
            .overlay(alignment: .topLeading) {
                if let onBack {
                    KidBackButton(s: s, action: onBack)
                        .padding(.leading, 40 * s)
                        .padding(.top, 30 * s)
                }
            }
            // Development helper: back to the screen list, out of the way in the corner.
            // Only shown when there is a screen list (opened from RootView).
            .overlay(alignment: .bottomTrailing) {
                if showScreens != nil {
                    viewScreensButton(s)
                        .padding(.trailing, 32 * s)
                        .padding(.bottom, 28 * s)
                        .opacity(focus == nil ? 1 : 0)   // hide while typing (keyboard is up)
                }
            }
        }
    }

    private func card(_ s: CGFloat) -> some View {
        VStack(spacing: 0) {
            Image(systemName: unlocked ? "lock.open.fill" : "lock.fill")
                .font(.system(size: TextSize.scaled(38 * s), weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 96 * s, height: 96 * s)
                .background(Circle().fill(LinearGradient(colors: [Kid.purpleLight, Kid.purple],
                                                         startPoint: .top, endPoint: .bottom)))
                .overlay(Circle().strokeBorder(.white, lineWidth: 4 * s))
                .shadow(color: Kid.purple.opacity(0.35), radius: 10 * s, y: 5 * s)
                .padding(.bottom, 18 * s)
                .accessibilityHidden(true)

            Text("Grown-ups only!")
                .font(.system(size: TextSize.scaled(38 * s), weight: .heavy, design: .rounded))
                .foregroundStyle(Kid.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 6 * s)
            Text("Ask a parent to log in to open Parent Mode.")
                .font(.system(size: TextSize.scaled(19 * s), weight: .medium, design: .rounded))
                .foregroundStyle(Kid.inkSoft)
                .multilineTextAlignment(.center)
                .padding(.bottom, 28 * s)

            VStack(spacing: 16 * s) {
                KidField(icon: "person.fill", error: failed, s: s) {
                    TextField("", text: $user, prompt: Text("User name").foregroundStyle(Kid.placeholder))
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .focused($focus, equals: .user)
                        .onSubmit { focus = .password }
                }

                KidField(icon: "key.fill", error: failed, s: s) {
                    Group {
                        if showPassword {
                            TextField("", text: $password, prompt: Text("Password").foregroundStyle(Kid.placeholder))
                        } else {
                            SecureField("", text: $password, prompt: Text("Password").foregroundStyle(Kid.placeholder))
                        }
                    }
                    .textContentType(.password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .focused($focus, equals: .password)
                    .onSubmit(tryUnlock)

                    Button { showPassword.toggle() } label: {
                        Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                            .font(.system(size: TextSize.scaled(20 * s)))
                            .foregroundStyle(Kid.purple.opacity(0.7))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(showPassword ? "Hide password" : "Show password")
                }

                if let notice, !failed {
                    Label(notice, systemImage: "checkmark.circle.fill")
                        .font(.system(size: TextSize.scaled(16 * s), weight: .bold, design: .rounded))
                        .foregroundStyle(Kid.green)
                        .padding(.horizontal, 18 * s)
                        .padding(.vertical, 10 * s)
                        .background(Capsule().fill(Kid.greenSoft))
                        .transition(.scale.combined(with: .opacity))
                }

                if failed {
                    Label("Oops! That's not right. Try again.", systemImage: "exclamationmark.circle.fill")
                        .font(.system(size: TextSize.scaled(16 * s), weight: .bold, design: .rounded))
                        .foregroundStyle(Kid.red)
                        .padding(.horizontal, 18 * s)
                        .padding(.vertical, 10 * s)
                        .background(Capsule().fill(Kid.redSoft))
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .modifier(Shake(amount: 10 * s, shakes: CGFloat(shake)))
            .animation(.default, value: shake)
            .padding(.bottom, 26 * s)

            unlockButton(s)

            HStack {
                linkButton("Forgot password?", s: s) { notice = nil; sheet = .forgot }
                Spacer()
                linkButton("New user? Create account", s: s) { notice = nil; sheet = .create }
            }
            .padding(.top, 20 * s)
        }
        .padding(.horizontal, 40 * s)
        .padding(.vertical, 36 * s)
        .frame(width: 540 * s)
        .background(RoundedRectangle(cornerRadius: 40 * s, style: .continuous).fill(.white))
        .overlay(RoundedRectangle(cornerRadius: 40 * s, style: .continuous).strokeBorder(Kid.border, lineWidth: 3 * s))
        .shadow(color: Kid.purple.opacity(0.14), radius: 24 * s, y: 10 * s)
        .animation(.spring(duration: 0.3), value: failed)
    }

    private func unlockButton(_ s: CGFloat) -> some View {
        let ready = !user.isEmpty && !password.isEmpty
        return Button(action: tryUnlock) {
            HStack(spacing: 10 * s) {
                Text("Unlock")
                Image(systemName: "lock.open.fill")
            }
            .font(.system(size: TextSize.scaled(26 * s), weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 70 * s)
            .background(Capsule().fill(Kid.green))
            .overlay(Capsule().strokeBorder(.white.opacity(0.9), lineWidth: 3 * s))
            .shadow(color: .black.opacity(ready ? 0.2 : 0.06), radius: 10 * s, y: 5 * s)
        }
        .buttonStyle(.plain)
        .disabled(!ready)
        .opacity(ready ? 1 : 0.5)
        .animation(.easeInOut(duration: 0.2), value: ready)
    }

    private func linkButton(_ title: String, s: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: TextSize.scaled(17 * s), weight: .bold, design: .rounded))
                .foregroundStyle(Kid.purpleText)
                .underline()
                .padding(.vertical, 8 * s)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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

    private func tryUnlock() {
        guard !user.isEmpty, !password.isEmpty else { return }
        if AuthService.checkParent(user: user, password: password) {
            failed = false
            focus = nil
            password = ""
            foxHop = true
            Task {
                try? await Task.sleep(for: .milliseconds(350))
                unlocked = true
            }
        } else {
            failed = true
            shake += 1
            password = ""
            focus = .password
        }
    }
}

/// Colours of the child screens (Tap the Letter, Activity intro).
private enum Kid {
    static let pageTop = Color(hex: 0xF0ECFD)
    static let pageBottom = Color(hex: 0xE6E0FA)
    static let purple = Color(hex: 0x6D54B7)
    static let purpleLight = Color(hex: 0x9479D8)
    static let purpleText = Color(hex: 0x5B4A9E)
    static let purpleBorder = Color(hex: 0xB7A6E0)
    static let ink = Color(hex: 0x3E3266)
    static let inkSoft = Color(hex: 0x5A4E7A)
    static let placeholder = Color(hex: 0x4E3F7A, opacity: 0.4)
    static let tile = Color(hex: 0xFFFDF7)
    static let border = Color(hex: 0xD8CDEF)
    static let green = Color(hex: 0x5AA463)
    static let red = Color(hex: 0xC0504D)
    static let redSoft = Color(hex: 0xFDECEC)
    static let greenSoft = Color(hex: 0xE6F4E7)
}

/// "New user", "Forgot password" (Parent Access) and "Change password" (Settings), in the same child style.
/// Both start with a grown-up check (a times-table question) so a child can't
/// make an account or change the password to get into Parent Mode.
struct ParentAccountSheet: View {
    enum Mode: String, Identifiable {
        case create, forgot, change
        var id: String { rawValue }
    }

    let mode: Mode
    /// Called after saving: the user name to fill in, and a short message to show.
    var onDone: (String, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var a = Int.random(in: 6...9)
    @State private var b = Int.random(in: 6...9)
    @State private var answer = ""
    @State private var passedCheck = false
    @State private var user = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var error: String?
    @State private var shake = 0

    private let s: CGFloat = 0.9
    private var savedUser: String? { AuthService.savedUser }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: TextSize.scaled(18 * s), weight: .bold))
                            .foregroundStyle(Kid.inkSoft)
                            .frame(width: 44 * s, height: 44 * s)
                            .background(Circle().fill(Kid.pageTop))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }

                Image(systemName: mode == .create ? "person.badge.plus" : "key.horizontal.fill")
                    .font(.system(size: TextSize.scaled(34 * s), weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 88 * s, height: 88 * s)
                    .background(Circle().fill(LinearGradient(colors: [Kid.purpleLight, Kid.purple],
                                                             startPoint: .top, endPoint: .bottom)))
                    .padding(.bottom, 16 * s)
                    .accessibilityHidden(true)

                Text(mode == .create ? "New parent account" : mode == .change ? "Change password" : "Forgot password?")
                    .font(.system(size: TextSize.scaled(32 * s), weight: .heavy, design: .rounded))
                    .foregroundStyle(Kid.ink)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 6 * s)
                Text(subtitle)
                    .font(.system(size: TextSize.scaled(18 * s), weight: .medium, design: .rounded))
                    .foregroundStyle(Kid.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 24 * s)

                VStack(spacing: 14 * s) {
                    if !passedCheck {
                        Text("What is \(a) × \(b)?")
                            .font(.system(size: TextSize.scaled(30 * s), weight: .heavy, design: .rounded))
                            .foregroundStyle(Kid.purpleText)
                        KidField(icon: "number", error: error != nil, s: s) {
                            TextField("", text: $answer, prompt: Text("Answer").foregroundStyle(Kid.placeholder))
                                .keyboardType(.numberPad)
                                .onSubmit(next)
                        }
                    } else if mode != .create && savedUser == nil {
                        Text("No parent account is saved on this iPad yet. Close this and tap \"New user\" to make one.")
                            .font(.system(size: TextSize.scaled(18 * s), weight: .semibold, design: .rounded))
                            .foregroundStyle(Kid.inkSoft)
                            .multilineTextAlignment(.center)
                            .padding(18 * s)
                            .frame(maxWidth: .infinity)
                            .background(RoundedRectangle(cornerRadius: 20 * s).fill(Kid.pageTop))
                    } else {
                        if mode == .create {
                            KidField(icon: "person.fill", error: false, s: s) {
                                TextField("", text: $user, prompt: Text("User name").foregroundStyle(Kid.placeholder))
                                    .textContentType(.username)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                            }
                        } else if let savedUser {
                            Label("Account: \(savedUser)", systemImage: "person.fill")
                                .font(.system(size: TextSize.scaled(18 * s), weight: .bold, design: .rounded))
                                .foregroundStyle(Kid.purpleText)
                        }
                        KidField(icon: "key.fill", error: false, s: s) {
                            SecureField("", text: $password, prompt: Text("New password").foregroundStyle(Kid.placeholder))
                                .textContentType(.newPassword)
                        }
                        KidField(icon: "key.fill", error: false, s: s) {
                            SecureField("", text: $confirm, prompt: Text("Type it again").foregroundStyle(Kid.placeholder))
                                .textContentType(.newPassword)
                                .onSubmit(save)
                        }
                    }

                    if let error {
                        Label(error, systemImage: "exclamationmark.circle.fill")
                            .font(.system(size: TextSize.scaled(16 * s), weight: .bold, design: .rounded))
                            .foregroundStyle(Kid.red)
                            .padding(.horizontal, 18 * s)
                            .padding(.vertical, 10 * s)
                            .background(Capsule().fill(Kid.redSoft))
                    }
                }
                .modifier(Shake(amount: 10 * s, shakes: CGFloat(shake)))
                .animation(.default, value: shake)
                .padding(.bottom, 24 * s)

                if !(passedCheck && mode != .create && savedUser == nil) {
                    Button(action: passedCheck ? save : next) {
                        Text(buttonTitle)
                            .font(.system(size: TextSize.scaled(24 * s), weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 64 * s)
                            .background(Capsule().fill(Kid.green))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(32 * s)
        }
        .background(Color.white)
        .animation(.spring(duration: 0.3), value: passedCheck)
        .animation(.spring(duration: 0.3), value: error)
    }

    private var subtitle: String {
        if !passedCheck { return "First, a quick grown-up check." }
        switch mode {
        case .create: return "Pick a user name and a password. They stay only on this iPad."
        case .forgot, .change: return "Set a new password for Parent Mode."
        }
    }

    private var buttonTitle: String {
        if !passedCheck { return "Next" }
        return mode == .create ? "Create account" : "Save new password"
    }

    private func fail(_ message: String) {
        error = message
        shake += 1
    }

    private func next() {
        if Int(answer.trimmingCharacters(in: .whitespaces)) == a * b {
            error = nil
            passedCheck = true
        } else {
            answer = ""
            a = Int.random(in: 6...9)
            b = Int.random(in: 6...9)
            fail("Not quite. Try this one.")
        }
    }

    private func save() {
        let name = user.trimmingCharacters(in: .whitespaces)
        if mode == .create && name.isEmpty { return fail("Please type a user name.") }
        if password.count < 4 { return fail("Use at least 4 characters.") }
        if password != confirm { return fail("The two passwords don't match.") }

        let ok = mode == .create
            ? AuthService.createAccount(user: name, password: password)
            : AuthService.resetPassword(to: password)
        guard ok else { return fail("Couldn't save. Please try again.") }

        let saved = mode == .create ? name : (savedUser ?? "")
        onDone(saved, mode == .create ? "Account made! Now log in." : "Password changed! Now log in.")
        dismiss()
    }
}

/// A chunky cream input like the letter tiles, with an icon on the left.
private struct KidField<Content: View>: View {
    var icon: String
    var error: Bool
    var s: CGFloat
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack(spacing: 14 * s) {
            Image(systemName: icon)
                .font(.system(size: TextSize.scaled(20 * s), weight: .semibold))
                .foregroundStyle(Kid.purple.opacity(0.75))
                .frame(width: 28 * s)
                .accessibilityHidden(true)
            content()
        }
        .font(.system(size: TextSize.scaled(22 * s), weight: .semibold, design: .rounded))
        .foregroundStyle(Color(hex: 0x4E3F7A))
        .padding(.horizontal, 20 * s)
        .frame(height: 66 * s)
        .background(RoundedRectangle(cornerRadius: 20 * s, style: .continuous).fill(Kid.tile))
        .overlay(RoundedRectangle(cornerRadius: 20 * s, style: .continuous)
            .strokeBorder(error ? Color(hex: 0xE99A9A) : Kid.border, lineWidth: 2.5 * s))
    }
}

/// Side-to-side shake for a wrong login.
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
