// 02 · Create Account
// Figma: Frame 75 (page "version 2"); layout and controls from the LexicoAuth design code.
//
// Switched off for now: Sign In does not open this screen until real accounts exist
// (give SignInView an `onCreateAccount` to switch it on).

import SwiftUI

struct CreateAccountView: View {
    let model: LXAuthModel
    var onCreated: () -> Void
    var onSignIn: () -> Void

    private enum Field: Hashable { case name, email, password }
    @FocusState private var focus: Field?
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var agreed = false          // must be ticked by the grown-up, never pre-ticked
    @State private var showErrors = false
    @State private var isLoading = false
    @State private var showTerms = false
    @State private var errorTick = 0

    private var nameError: String? {
        guard showErrors else { return nil }
        return name.lxTrimmed.count < 2 ? "Please type your name." : nil
    }

    private var emailError: String? {
        guard showErrors else { return nil }
        if email.lxTrimmed.isEmpty { return "Please type your email." }
        return LXValidate.isEmail(email) ? nil : "This email looks wrong. Try name@example.com"
    }

    private var passwordError: String? {
        guard showErrors else { return nil }
        return password.count < 8 ? "Use 8 or more characters." : nil
    }

    private var consentError: Bool { showErrors && !agreed }

    var body: some View {
        LXSplitLayout(bubble: "A grown-up should make the account. Then we can play!") {
            VStack(alignment: .leading, spacing: 0) {
                LXBackLink(title: "Sign in", action: onSignIn)
                    .padding(.bottom, 18)

                LXTitle(title: "Create your account", subtitle: "One family account. Add every learner inside.")
                    .padding(.bottom, 32)

                VStack(alignment: .leading, spacing: 18) {
                    LXTextField(label: "Your name", icon: "person", prompt: "Your first name",
                                text: $name, kind: .name, error: nameError,
                                focus: $focus, id: .name)
                        .submitLabel(.next)
                        .onSubmit { focus = .email }

                    LXTextField(label: "Email", icon: "envelope", prompt: "name@example.com",
                                text: $email, kind: .email, error: emailError,
                                focus: $focus, id: .email)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }

                    VStack(alignment: .leading, spacing: 8) {
                        LXTextField(label: "Password", icon: "key", prompt: "Make a password",
                                    text: $password, kind: .password(isNew: true), error: passwordError,
                                    focus: $focus, id: .password)
                            .submitLabel(.done)
                            .onSubmit { focus = nil }
                        if passwordError == nil {
                            LXRuleRow(text: "8 or more characters", met: password.count >= 8)
                        }
                    }
                }

                consentRow
                    .padding(.top, 22)
                    .padding(.bottom, 26)

                LXPrimaryButton(title: "Create account", isLoading: isLoading, action: create)
                    .disabled(isLoading)

                HStack(spacing: 6) {
                    Text("Already have an account?")
                        .foregroundStyle(LX.inkSoft)
                    Button("Sign in", action: onSignIn)
                        .fontWeight(.bold)
                        .foregroundStyle(LX.green)
                        .frame(minHeight: 48)
                }
                .font(LX.font(20))
                .tracking(0.3)
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
            }
        }
        .sheet(isPresented: $showTerms) { LXTermsSheet() }
        .sensoryFeedback(.error, trigger: errorTick)
    }

    private var consentRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 14) {
                LXCheckbox(isOn: $agreed, hasError: consentError)
                Text("I'm a parent or guardian, and I agree to the **[Terms and Child Privacy Policy](lexico://terms)**.")
                    .font(LX.font(19))
                    .foregroundStyle(LX.ink)
                    .tint(LX.blue)
                    .tracking(0.3)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
                    .environment(\.openURL, OpenURLAction { _ in
                        showTerms = true
                        return .handled
                    })
            }
            if consentError {
                LXErrorText(text: "Please tick the box to continue.")
                    .padding(.leading, 70)
            }
        }
    }

    private func create() {
        withAnimation(.snappy) { showErrors = true }
        if nameError != nil { focus = .name; errorTick += 1; return }
        if emailError != nil { focus = .email; errorTick += 1; return }
        if passwordError != nil { focus = .password; errorTick += 1; return }
        if !agreed { focus = nil; errorTick += 1; return }
        focus = nil
        isLoading = true
        // UI only: replace with your real "create account" call.
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            model.parentName = name.lxTrimmed
            model.email = email.lxTrimmed
            isLoading = false
            onCreated()
        }
    }
}

#Preview(traits: .landscapeLeft) {
    CreateAccountView(model: LXAuthModel(), onCreated: {}, onSignIn: {})
}
