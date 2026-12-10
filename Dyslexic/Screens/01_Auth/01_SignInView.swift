// 01 · Sign In
// Figma: Frame 70 (page "version 2"); layout and controls from the LexicoAuth design code.
//
// For now there is no server, so there is one fixed test account (see `TestAccount` below).
// • Sign in      -> checks the username and password, then opens "Who's using?"
// • Sign up, Apple, Google and "Forgot password?" are shown but switched off until real accounts exist.
//   They switch on when the screen is given `onCreateAccount`.

import SwiftUI

/// TEMPORARY test account until real sign-in exists. This is not security: anyone who reads the
/// code can see it. Replace it with the real sign-in call before the app goes to anyone else.
enum TestAccount {
    static let username = "admin@123"
    static let password = "123"

    static func matches(username: String, password: String) -> Bool {
        username.lxTrimmed.lowercased() == Self.username && password == Self.password
    }
}

struct SignInView: View {
    let model: LXAuthModel
    var onSignedIn: () -> Void
    /// Opens "Create account". Nil = sign-up is switched off (the link is shown faded and does nothing).
    var onCreateAccount: (() -> Void)? = nil

    private enum Field: Hashable { case username, password }
    @FocusState private var focus: Field?
    @State private var username = ""
    @State private var password = ""
    @State private var showErrors = false
    @State private var wrongLogin = false
    @State private var loading: LXLoading?
    @State private var showForgot = false
    @State private var errorTick = 0

    private var accountsReady: Bool { onCreateAccount != nil }

    private var usernameError: String? {
        guard showErrors else { return nil }
        return username.lxTrimmed.isEmpty ? "Please type your username." : nil
    }

    private var passwordError: String? {
        guard showErrors else { return nil }
        if password.isEmpty { return "Please type your password." }
        return wrongLogin ? "That username or password is not right. Please try again." : nil
    }

    var body: some View {
        // Just the mascot here: no speech bubble and no greeting read aloud.
        LXSplitLayout {
            VStack(alignment: .leading, spacing: 0) {
                LXTitle(title: "Welcome back", subtitle: "Sign in to keep learning.")
                    .padding(.bottom, 32)

                VStack(alignment: .leading, spacing: 16) {
                    LXTextField(label: "Username", icon: "person", prompt: "Your username",
                                text: $username, kind: .username, error: usernameError,
                                focus: $focus, id: .username)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }

                    LXTextField(label: "Password", icon: "key", prompt: "Your password",
                                text: $password, kind: .password(isNew: false), error: passwordError,
                                focus: $focus, id: .password)
                        .submitLabel(.go)
                        .onSubmit(signIn)
                }
                .onChange(of: username) { wrongLogin = false }
                .onChange(of: password) { wrongLogin = false }

                HStack {
                    Spacer()
                    Button("Forgot password?") { showForgot = true }
                        .font(LX.font(19, .semibold))
                        .foregroundStyle(LX.blue)
                        .frame(minHeight: 48)
                        .disabled(!accountsReady)
                        .opacity(accountsReady ? 1 : 0.4)
                }
                .padding(.top, 4)
                .padding(.bottom, 12)

                LXPrimaryButton(title: "Sign in", isLoading: loading == .username, action: signIn)
                    .disabled(loading != nil)

                LXOrDivider()
                    .padding(.vertical, 24)

                HStack(spacing: 16) {
                    LXSocialButton(provider: .apple, isLoading: loading == .apple) { socialSignIn(.apple) }
                    LXSocialButton(provider: .google, isLoading: loading == .google) { socialSignIn(.google) }
                }
                .disabled(loading != nil || !accountsReady)
                .opacity(accountsReady ? 1 : 0.45)

                Button("Create account") { onCreateAccount?() }
                    .font(LX.font(20, .bold))
                    .tracking(0.3)
                    .foregroundStyle(LX.green)
                    .frame(minHeight: 48)
                    .disabled(!accountsReady)
                    .opacity(accountsReady ? 1 : 0.45)
                    // No "coming soon" line on screen, so VoiceOver still says why it does nothing.
                    .accessibilityHint(accountsReady ? "" : "Not available yet.")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 24)
            }
        }
        .sheet(isPresented: $showForgot) {
            LXForgotPasswordSheet()
        }
        .sensoryFeedback(.error, trigger: errorTick)
    }

    private func signIn() {
        wrongLogin = false
        withAnimation(.snappy) { showErrors = true }
        if usernameError != nil { focus = .username; errorTick += 1; return }
        if passwordError != nil { focus = .password; errorTick += 1; return }
        focus = nil
        loading = .username
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            loading = nil
            if TestAccount.matches(username: username, password: password) {
                model.email = username.lxTrimmed
                onSignedIn()
            } else {
                // Keep what was typed (the eye button shows it), so it is easy to spot the mistake.
                // The message goes away as soon as either field is changed.
                withAnimation(.snappy) { wrongLogin = true }
                focus = .password
                errorTick += 1
            }
        }
    }

    /// UI only for now (switched off until real accounts exist).
    private func socialSignIn(_ provider: LXSocialProvider) {
        focus = nil
        loading = provider == .apple ? .apple : .google
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            loading = nil
            onSignedIn()
        }
    }
}

private enum LXLoading: Hashable { case username, apple, google }

#Preview("Sign in", traits: .landscapeLeft) {
    SignInView(model: LXAuthModel(), onSignedIn: {})
}

#Preview("Sign in, portrait", traits: .portrait) {
    SignInView(model: LXAuthModel(), onSignedIn: {})
}
