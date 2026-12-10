// 34 · Settings
// Figma: Frame 129 (page "version 2"), simplified so every control really works.
//
// • Reading voice: who reads (Sarvam bulbul:v3 voices), speed and pitch as big
//   Slow / Normal / Fast style buttons, and "Play sample". Saved at once (AppSettings),
//   so the next word the app reads uses the new voice.
// • Reading comfort: text size and "Reduce animations", applied to the whole app (AppComfort).
// • Screen colour: a soft colour tint over every screen, child and parent (AppComfort).
// • Child & reminder: the child's name, and a daily reminder notification (ReminderService).
// • Parent account: change the Parent Mode password (or make an account), Keychain-backed,
//   and "Lock Parent Mode" to go back to the child's side.
// There is no Save button: every change is saved as soon as it is made.

import SwiftUI

struct SettingsView: View {
    @State private var settings = AppSettings.shared
    @State private var speech = SpeechService.shared
    @State private var accountSheet: ParentAccountSheet.Mode?
    @State private var savedUser = AuthService.savedUser
    @State private var notice: String?
    @State private var profile = ChildNameStore.shared
    @State private var editingName = false
    @State private var draftName = ""
    @State private var reminderNote: String?
    @Environment(\.parentExit) private var exitParentMode
    @Environment(\.dismiss) private var dismiss

    private let textSizes: [(String, Double)] = [("Normal", 1.0), ("Large", 1.15), ("Extra large", 1.3)]

    private let speeds: [(String, Double)] = [("Slow", 0.85), ("Normal", 1.0), ("Fast", 1.15)]
    private let pitches: [(String, Double)] = [("Lower", -0.15), ("Normal", 0), ("Higher", 0.15)]

    var body: some View {
        ParentScreen(selected: .settings,
                     title: "Settings",
                     subtitle: "Simple choices for your child's app. Changes save by themselves.") { s in
            voiceCard(s)
            HStack(alignment: .top, spacing: 20 * s) {
                readingComfortCard(s)
                pageColourCard(s)
            }
            .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 20 * s) {
                childAndReminderCard(s)
                accountCard(s)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .alert("Child's name", isPresented: $editingName) {
            TextField("First name", text: $draftName)
                .textInputAutocapitalization(.words)
            Button("Save") { profile.name = draftName.trimmingCharacters(in: .whitespaces) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Shown on your child's profile and in Parent Mode.")
        }
        .onDisappear { speech.stop() }
        .sheet(item: $accountSheet) { mode in
            ParentAccountSheet(mode: mode) { _, message in
                savedUser = AuthService.savedUser
                notice = message.replacingOccurrences(of: " Now log in.", with: "")
            }
        }
    }

    // MARK: - Reading voice

    private func voiceCard(_ s: CGFloat) -> some View {
        let purple = Color(hex: 0x6D54B7)
        return VStack(alignment: .leading, spacing: 22 * s) {
            HStack {
                SectionHeader(icon: "speaker.wave.2.fill", tint: purple, title: "Reading voice",
                              subtitle: "The voice that reads letters and words to your child.", s: s)
                Spacer()
                Button(action: playSample) {
                    Label("Play sample", systemImage: "play.fill")
                        .font(.system(size: TextSize.scaled(17 * s), weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24 * s)
                        .frame(height: 52 * s)
                        .background(Capsule().fill(purple))
                        .shadow(color: purple.opacity(0.3), radius: 6 * s, y: 3 * s)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Plays a short sentence in the chosen voice")
            }

            VStack(alignment: .leading, spacing: 10 * s) {
                Label("Who reads", systemImage: "person.wave.2.fill")
                    .font(.system(size: TextSize.scaled(16 * s), weight: .semibold))
                    .foregroundStyle(ParentPalette.ink)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10 * s), count: 5),
                          spacing: 10 * s) {
                    ForEach(AppSettings.voices, id: \.self) { name in
                        let on = settings.voice == name
                        Button { settings.voice = name } label: {
                            Text(name.capitalized)
                                .font(.system(size: TextSize.scaled(16 * s), weight: .semibold, design: .rounded))
                                .foregroundStyle(on ? .white : ParentPalette.ink)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48 * s)
                                .background(RoundedRectangle(cornerRadius: 14 * s, style: .continuous)
                                    .fill(on ? purple : ParentPalette.field))
                                .overlay(RoundedRectangle(cornerRadius: 14 * s, style: .continuous)
                                    .strokeBorder(on ? purple : ParentPalette.fieldBorder, lineWidth: 1.5 * s))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }

            HStack(alignment: .top, spacing: 24 * s) {
                OptionRow(title: "Speed", icon: "tortoise.fill", options: speeds,
                          value: settings.voiceSpeed, tint: purple, s: s) { settings.voiceSpeed = $0 }
                OptionRow(title: "Pitch", icon: "waveform", options: pitches,
                          value: settings.voicePitch, tint: purple, s: s) { settings.voicePitch = $0 }
            }
        }
        .padding(26 * s)
        .modifier(SoftCard(tint: purple, s: s))
    }

    // MARK: - Screen colour

    private func pageColourCard(_ s: CGFloat) -> some View {
        let blue = ParentPalette.blue
        return VStack(alignment: .leading, spacing: 20 * s) {
            SectionHeader(icon: "paintpalette.fill", tint: blue, title: "Screen colour",
                          subtitle: "Tints every screen, like a coloured reading sheet.", s: s)
            HStack(spacing: 14 * s) {
                ForEach(PageTint.allCases) { tint in
                    let on = tint == settings.pageTint
                    Button { settings.pageTint = tint } label: {
                        VStack(spacing: 8 * s) {
                            RoundedRectangle(cornerRadius: 16 * s, style: .continuous)
                                .fill(tint.swatch)
                                .frame(height: 64 * s)
                                .overlay(RoundedRectangle(cornerRadius: 16 * s, style: .continuous)
                                    .strokeBorder(on ? ParentPalette.blueText : tint.swatchBorder,
                                                  lineWidth: (on ? 3 : 1.5) * s))
                                .overlay {
                                    if on {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: TextSize.scaled(24 * s)))
                                            .foregroundStyle(.white, ParentPalette.blueText)
                                    }
                                }
                            Text(tint.name)
                                .font(.system(size: TextSize.scaled(14 * s), weight: on ? .bold : .medium))
                                .foregroundStyle(on ? ParentPalette.blueText : ParentPalette.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(tint.name) screen colour")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            Spacer(minLength: 0)
        }
        .padding(26 * s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .modifier(SoftCard(tint: blue, s: s))
        .animation(.spring(duration: 0.25), value: settings.pageTint)
    }

    // MARK: - Reading comfort

    private func readingComfortCard(_ s: CGFloat) -> some View {
        let green = ParentPalette.green
        return VStack(alignment: .leading, spacing: 20 * s) {
            SectionHeader(icon: "textformat.size", tint: green, title: "Reading comfort",
                          subtitle: "Used everywhere in the app, for your child too.", s: s)

            OptionRow(title: "Text size", icon: "textformat.size", options: textSizes,
                      value: settings.textScale, tint: green, s: s) { settings.textScale = $0 }

            Text("Aa   b d p q   dog")
                .font(.system(size: TextSize.scaled(28 * s), weight: .bold, design: .rounded))
                .foregroundStyle(ParentPalette.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10 * s)
                .background(RoundedRectangle(cornerRadius: 14 * s, style: .continuous).fill(.white))
                .accessibilityLabel("Text size preview")

            BigToggle(title: "Reduce animations",
                      detail: "Stops moving backgrounds, pulsing and wobbles.",
                      isOn: $settings.reduceAnimations, tint: green, s: s)
            Spacer(minLength: 0)
        }
        .padding(26 * s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .modifier(SoftCard(tint: green, s: s))
    }

    // MARK: - Child & reminder

    private func childAndReminderCard(_ s: CGFloat) -> some View {
        let pink = Color(hex: 0xD45D8C)
        let reminderTime = Binding<Date>(
            get: {
                Calendar.current.date(bySettingHour: settings.reminderMinutes / 60,
                                      minute: settings.reminderMinutes % 60, second: 0, of: .now) ?? .now
            },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                settings.reminderMinutes = (c.hour ?? 18) * 60 + (c.minute ?? 0)
                if settings.reminderOn { Task { _ = await ReminderService.schedule(minutes: settings.reminderMinutes) } }
            })
        let reminderOn = Binding<Bool>(
            get: { settings.reminderOn },
            set: { on in
                reminderNote = nil
                settings.reminderOn = on
                if on {
                    Task {
                        if !(await ReminderService.schedule(minutes: settings.reminderMinutes)) {
                            settings.reminderOn = false
                            reminderNote = "Notifications are off for this app. Turn them on in the iPad's Settings app."
                        }
                    }
                } else {
                    ReminderService.cancel()
                }
            })

        return VStack(alignment: .leading, spacing: 18 * s) {
            SectionHeader(icon: "person.fill", tint: pink, title: "Child & reminder",
                          subtitle: "Your child's name and a gentle daily nudge.", s: s)

            HStack(spacing: 12 * s) {
                Text(profile.hasName ? profile.initial : "?")
                    .font(.system(size: TextSize.scaled(20 * s), weight: .bold))
                    .foregroundStyle(pink)
                    .frame(width: 46 * s, height: 46 * s)
                    .background(Circle().fill(pink.opacity(0.12)))
                VStack(alignment: .leading, spacing: 2 * s) {
                    Text(profile.hasName ? profile.name : "No name yet")
                        .font(.system(size: TextSize.scaled(18 * s), weight: .bold))
                        .foregroundStyle(ParentPalette.ink)
                    Text("Child's name")
                        .font(.system(size: TextSize.scaled(13 * s)))
                        .foregroundStyle(ParentPalette.secondary)
                }
                Spacer()
                Button {
                    draftName = profile.name
                    editingName = true
                } label: {
                    Text(profile.hasName ? "Edit" : "Add name")
                        .font(.system(size: TextSize.scaled(15 * s), weight: .semibold))
                        .foregroundStyle(pink)
                        .padding(.horizontal, 18 * s)
                        .frame(height: 40 * s)
                        .background(Capsule().fill(pink.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
            .padding(14 * s)
            .background(RoundedRectangle(cornerRadius: 16 * s, style: .continuous).fill(.white))

            BigToggle(title: "Daily learning reminder",
                      detail: settings.reminderOn ? "A notification every day at this time." : "Off",
                      isOn: reminderOn, tint: pink, s: s)

            if settings.reminderOn {
                HStack {
                    Label("Remind me at", systemImage: "bell.fill")
                        .font(.system(size: TextSize.scaled(16 * s), weight: .semibold))
                        .foregroundStyle(ParentPalette.ink)
                    Spacer()
                    DatePicker("Reminder time", selection: reminderTime, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .tint(pink)
                }
                .padding(.horizontal, 14 * s)
                .frame(height: 56 * s)
                .background(RoundedRectangle(cornerRadius: 16 * s, style: .continuous).fill(.white))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if let reminderNote {
                Label(reminderNote, systemImage: "exclamationmark.circle.fill")
                    .font(.system(size: TextSize.scaled(14 * s), weight: .medium))
                    .foregroundStyle(ParentPalette.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(26 * s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .modifier(SoftCard(tint: pink, s: s))
        .animation(.easeInOut(duration: 0.25), value: settings.reminderOn)
    }

    // MARK: - Parent account

    private func accountCard(_ s: CGFloat) -> some View {
        let orange = Color(hex: 0xD98A1C)
        return VStack(alignment: .leading, spacing: 18 * s) {
            SectionHeader(icon: "lock.fill", tint: orange, title: "Parent account",
                          subtitle: "Keeps Parent Mode for grown-ups only.", s: s)

            HStack(spacing: 12 * s) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: TextSize.scaled(28 * s)))
                    .foregroundStyle(orange)
                VStack(alignment: .leading, spacing: 2 * s) {
                    Text(savedUser ?? "No account yet")
                        .font(.system(size: TextSize.scaled(18 * s), weight: .bold))
                        .foregroundStyle(ParentPalette.ink)
                    Text(savedUser == nil ? "Make one so only you can open Parent Mode." : "Saved safely on this iPad.")
                        .font(.system(size: TextSize.scaled(14 * s)))
                        .foregroundStyle(ParentPalette.secondary)
                }
            }
            .padding(14 * s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16 * s, style: .continuous).fill(.white))

            if let notice {
                Label(notice, systemImage: "checkmark.circle.fill")
                    .font(.system(size: TextSize.scaled(14 * s), weight: .semibold))
                    .foregroundStyle(ParentPalette.green)
            }

            Spacer(minLength: 0)

            Button {
                notice = nil
                accountSheet = savedUser == nil ? .create : .change
            } label: {
                Label(savedUser == nil ? "Create account" : "Change password",
                      systemImage: savedUser == nil ? "person.badge.plus" : "key.fill")
                    .font(.system(size: TextSize.scaled(17 * s), weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52 * s)
                    .background(Capsule().fill(orange))
            }
            .buttonStyle(.plain)

            Button {
                speech.stop()
                if let exitParentMode { exitParentMode() } else { dismiss() }
            } label: {
                Label("Lock Parent Mode", systemImage: "lock.fill")
                    .font(.system(size: TextSize.scaled(16 * s), weight: .bold))
                    .foregroundStyle(orange)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48 * s)
                    .background(Capsule().fill(.white))
                    .overlay(Capsule().strokeBorder(orange.opacity(0.5), lineWidth: 1.5 * s))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Goes back to the child's side. A grown-up login is needed to come back.")
        }
        .padding(26 * s)
        .frame(width: 400 * s)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .modifier(SoftCard(tint: orange, s: s))
    }

    // MARK: - Actions

    private func playSample() {
        speech.preview("Hello! I am your reading buddy. Danny is a daring dog.",
                       voice: settings.voice, speed: settings.voiceSpeed, pitch: settings.voicePitch)
    }
}

// MARK: - Pieces

/// White card with a soft colour wash and border in the section's colour.
private struct SoftCard: ViewModifier {
    var tint: Color
    var s: CGFloat
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: 26 * s, style: .continuous)
                .fill(LinearGradient(colors: [tint.opacity(0.06), tint.opacity(0.13)],
                                     startPoint: .top, endPoint: .bottom))
                .background(RoundedRectangle(cornerRadius: 26 * s, style: .continuous).fill(.white)))
            .overlay(RoundedRectangle(cornerRadius: 26 * s, style: .continuous)
                .strokeBorder(tint.opacity(0.3), lineWidth: 2 * s))
    }
}

private struct SectionHeader: View {
    var icon: String
    var tint: Color
    var title: String
    var subtitle: String
    var s: CGFloat
    var body: some View {
        HStack(spacing: 14 * s) {
            Image(systemName: icon)
                .font(.system(size: TextSize.scaled(22 * s), weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 52 * s, height: 52 * s)
                .background(RoundedRectangle(cornerRadius: 16 * s, style: .continuous).fill(tint))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3 * s) {
                Text(title)
                    .font(.system(size: TextSize.scaled(22 * s), weight: .heavy, design: .rounded))
                    .foregroundStyle(ParentPalette.ink)
                Text(subtitle)
                    .font(.system(size: TextSize.scaled(14 * s)))
                    .foregroundStyle(ParentPalette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A big on/off row with a short explanation under the title.
private struct BigToggle: View {
    var title: String
    var detail: String
    @Binding var isOn: Bool
    var tint: Color
    var s: CGFloat
    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2 * s) {
                Text(title)
                    .font(.system(size: TextSize.scaled(17 * s), weight: .semibold))
                    .foregroundStyle(ParentPalette.ink)
                Text(detail)
                    .font(.system(size: TextSize.scaled(13 * s)))
                    .foregroundStyle(ParentPalette.secondary)
            }
        }
        .tint(tint)
        .padding(.horizontal, 14 * s)
        .frame(minHeight: 64 * s)
        .background(RoundedRectangle(cornerRadius: 16 * s, style: .continuous).fill(.white))
    }
}

/// Three big buttons (for example Slow / Normal / Fast). The one nearest the saved value is lit.
private struct OptionRow: View {
    var title: String
    var icon: String
    var options: [(String, Double)]
    var value: Double
    var tint: Color
    var s: CGFloat
    var onPick: (Double) -> Void

    var body: some View {
        let nearest = options.min { abs($0.1 - value) < abs($1.1 - value) }?.0
        VStack(alignment: .leading, spacing: 10 * s) {
            Label(title, systemImage: icon)
                .font(.system(size: TextSize.scaled(16 * s), weight: .semibold))
                .foregroundStyle(ParentPalette.ink)
            HStack(spacing: 6 * s) {
                ForEach(options, id: \.0) { option in
                    let on = option.0 == nearest
                    Button { onPick(option.1) } label: {
                        Text(option.0)
                            .font(.system(size: TextSize.scaled(16 * s), weight: .semibold, design: .rounded))
                            .foregroundStyle(on ? .white : ParentPalette.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46 * s)
                            .background(RoundedRectangle(cornerRadius: 12 * s, style: .continuous)
                                .fill(on ? tint : .clear))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(title): \(option.0)")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(5 * s)
            .background(RoundedRectangle(cornerRadius: 16 * s, style: .continuous).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 16 * s, style: .continuous)
                .strokeBorder(ParentPalette.fieldBorder, lineWidth: 1))
            .animation(.spring(duration: 0.25), value: nearest)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview(traits: .landscapeLeft) {
    NavigationStack { SettingsView() }
}
