# Contributing to lexico-ios

Lexico is a learning product for children with dyslexia. Every change should keep the experience accessible and keep children's data safe.

## Workflow

1. Branch from `develop` (or from `main` for a hotfix). Use these names:

   | Type | Example |
   |---|---|
   | Feature | `feature/onboarding` |
   | Bug fix | `fix/login-crash` |
   | Refactor | `refactor/network-layer` |
   | Docs | `docs/api-documentation` |
   | Release | `release/1.0.0` |
   | Hotfix | `hotfix/authentication` |

2. Commit using [Conventional Commits](https://www.conventionalcommits.org/):
   `feat: add onboarding flow`, `fix: resolve authentication issue`, `docs: …`, `test: …`, `refactor: …`, `chore: …`, `ci: …`.
3. Open a pull request into `develop` and fill in the template.
4. Wait for CI to pass and for at least one approval from a code owner.
5. Squash-merge. The branch is deleted automatically.

> **Note:** The organization is on GitHub Free, so private repositories can't enforce branch protection. Reviews and green CI are a team rule, not a technical gate. Don't push straight to `main` or `develop`.

## Versioning and releases

We follow [Semantic Versioning](https://semver.org/). Releases are cut from `release/x.y.z`, merged into `main`, tagged `vX.Y.Z` and merged back into `develop`. Record each change in `CHANGELOG.md` under **Unreleased**.

## Ground rules

- Never commit secrets, certificates, provisioning profiles, API keys or `.env` files.
- Never use real children's names, voices, photos or other personal data in code, tests, fixtures, logs or screenshots. Use obviously fake data.
- Accessibility is part of "done": Dynamic Type, VoiceOver labels, colour contrast and dyslexia-friendly typography.
