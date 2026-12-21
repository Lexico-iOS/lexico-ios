# lexico-ios

The native iOS / iPadOS app for **Lexico**, a learning product for children with dyslexia. It will be built with SwiftUI.

## Status: starting fresh

There's no app code in this repository yet. The earlier Sound Safari prototype was removed so the app can be rebuilt from a clean base. It's still in git history at commit `be36a78`.

What's here today:

| Path | Contents |
|---|---|
| [`SKILL.md`](SKILL.md) | Index of the Claude Code skills that ship with this repo |
| [`.claude/skills/`](.claude/skills/) | Those skills, each with its original licence |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) | Branching, commit and pull request conventions |
| [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md) | How we work together |
| `.gitignore` | Keeps build output, signing assets and `.env` files out of git |

## Running the app

1. Open `Dyslexic.xcodeproj` in Xcode and pick an iPad simulator or device.
2. Create `Dyslexic/Config/Secrets.swift` (make the `Config` folder if it isn't there). It's in `.gitignore`, so never commit it:

   ```swift
   enum Secrets {
       static let sarvamAPIKey = "" // ask the team lead for the key
   }
   ```

   With an empty key the app still runs; only Sarvam voices are off.
3. Run with ⌘R. Speech (Sound Safari) needs Dictation on: Settings → General → Keyboard → Enable Dictation.

## Working with Claude Code

Open the repository in Claude Code and the skills in `.claude/skills/` load automatically. These are the most useful for this app:

- `swiftui-screens`, `swiftui-flows`: build native SwiftUI screens and multi-step flows
- `swiftui-review`, `ios-review`: review UI for accessibility, Dynamic Type, dark mode and App Store issues
- `ponytail-review`: keep changes small and focused

See [`SKILL.md`](SKILL.md) for the full list.

## Ground rules

- Our users are children. Accessibility (Dynamic Type, VoiceOver, contrast, dyslexia-friendly typography) is part of "done".
- Never commit real children's names, voices, photos or other personal data, in code, tests, fixtures or screenshots.
- Never commit secrets, certificates, provisioning profiles or your own `DEVELOPMENT_TEAM`.

Related guidance lives in the other repositories:

- `lexico-docs`: architecture, ADRs, git workflow, testing, children's data protection
- `lexico-design-system`: colour tokens, typography and accessibility rules

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Branch from `develop`, use Conventional Commits, and open a pull request.

## Licence

No licence has been chosen yet. All rights are reserved until the owners decide.
