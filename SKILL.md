# Skills

This repository ships [Claude Code skills](https://docs.claude.com/en/docs/claude-code/skills) under `.claude/skills/`. Anyone who opens this repo in Claude Code gets them automatically, without installing plugins.

- Call a skill by name (`/swiftui-screens`), or let Claude pick one when the task matches its description.
- Each skill keeps its original licence file. Don't remove them.
- To update a skill, re-copy it from its upstream plugin rather than editing it here, so updates stay easy to diff.

## Most relevant to lexico-ios

`swiftui-screens`, `swiftui-flows` and `swiftui-review` for building and reviewing SwiftUI UI. `ios-review` for accessibility and App Store checks. `ponytail-review` for keeping diffs small.

## iOS & SwiftUI design

| Skill | What it does | Source | Licence |
|---|---|---|---|
| [`ios-flows`](.claude/skills/ios-flows/SKILL.md) | Plan an iPhone app flow from how real apps handle it before building it: onboarding, sign-up and sign-in, paywalls and trials, permissions, subscription management and cancellation, account deletion, settings, search and checkout. | mobile-app-design | MIT |
| [`ios-review`](.claude/skills/ios-review/SKILL.md) | Review an existing iPhone app screen or flow and list what to fix, most important first: navigation, layout and safe areas, touch targets, Dynamic Type, dark mode, accessibility, missing states, permissions, paywall and App Store issues. | mobile-app-design | MIT |
| [`ios-screens`](.claude/skills/ios-screens/SKILL.md) | Build iPhone app screens that feel native instead of like a website in an app. | mobile-app-design | MIT |
| [`swiftui-flows`](.claude/skills/swiftui-flows/SKILL.md) | Plan a multi-step iPhone flow from how real apps handle it, then build it in SwiftUI: onboarding, sign up and sign in (including Sign in with Apple), paywalls and trials with StoreKit, permissions, subscription management and cancellation, account deletion, settings and checkout. | swiftui-app-design | MIT |
| [`swiftui-review`](.claude/skills/swiftui-review/SKILL.md) | Review existing SwiftUI screens or flows and list what to fix, most important first: non-native navigation, custom controls that fight the system, fixed font sizes, colors that break in dark mode, missing accessibility labels, small touch targets, missing loading, empty and error states, permission timing, and paywall or App Store issues. | swiftui-app-design | MIT |
| [`swiftui-screens`](.claude/skills/swiftui-screens/SKILL.md) | Build SwiftUI screens that feel like a native iPhone app instead of a website in a frame: NavigationStack and TabView, List and Form, sheets and detents, toolbars, search, swipe actions, SF Symbols, Dynamic Type, dark mode, accessibility, and loading, empty and error states, checked in Xcode previews on small and large iPhones. | swiftui-app-design | MIT |

## Front-end design

| Skill | What it does | Source | Licence |
|---|---|---|---|
| [`frontend-design`](.claude/skills/frontend-design/SKILL.md) | Guidance for distinctive, intentional visual design when building new UI or reshaping an existing one. | frontend-design | Apache-2.0 |

## API engineering (Postman)

| Skill | What it does | Source | Licence |
|---|---|---|---|
| [`ai-readiness`](.claude/skills/ai-readiness/SKILL.md) | Use when assessing or improving how well AI agents can discover, call, and recover from errors with an API. | postman | Apache-2.0 |
| [`api-discovery`](.claude/skills/api-discovery/SKILL.md) | Use when finding an API or owner, integrating a public provider, locating Postman resources, or investigating consumers and change impact across services. | postman | Apache-2.0 |
| [`api-documentation`](.claude/skills/api-documentation/SKILL.md) | Use when defining or improving an API contract, generating documentation from a collection or OpenAPI spec, publishing API docs, or sharing a documentation link. | postman | Apache-2.0 |
| [`api-engineer`](.claude/skills/api-engineer/SKILL.md) | Use when an HTTP API task spans several steps, such as building a new endpoint end to end with its contract, implementation, tests and mocks, or when it is API work and no narrower Postman skill fits. | postman | Apache-2.0 |
| [`api-mocking`](.claude/skills/api-mocking/SKILL.md) | Use when something needs an API that isn't built or reachable yet (a frontend, client or demo), when other teams should build against your API before it ships, or when asked to mock an API or fake a backend. | postman | Apache-2.0 |
| [`api-monitoring`](.claude/skills/api-monitoring/SKILL.md) | Use when setting up recurring API checks, running or diagnosing a Postman Monitor, changing its schedule, or reaching private APIs through a self-hosted runner. | postman | Apache-2.0 |
| [`api-simulation`](.claude/skills/api-simulation/SKILL.md) | Use when you add or change code that calls other services and need to run it, test it, prove a fix or reproduce an upstream failure (timeouts, 5xx, 409, 429) end to end, locally or in CI, without the real services because they're unreachable, need credentials, cost money, have side effects or don't exist yet. | postman | Apache-2.0 |
| [`api-testing`](.claude/skills/api-testing/SKILL.md) | Use when testing an endpoint with real HTTP requests, running collection assertions, or checking real application traffic against an API contract. | postman | Apache-2.0 |
| [`application-testing`](.claude/skills/application-testing/SKILL.md) | Use when connecting Playwright end-to-end tests to Postman — capturing their network traffic, generating a collection from that traffic, matching it against a collection contract, measuring which APIs the tests cover, setting it up in CI, or debugging why capture shows nothing. | postman | Apache-2.0 |
| [`ci-integration`](.claude/skills/ci-integration/SKILL.md) | Use when adding API tests, structural or governance lint, or AI-readiness gates to CI, or publishing reviewed API artifacts to a Postman workspace after merge. | postman | Apache-2.0 |
| [`cli-install`](.claude/skills/cli-install/SKILL.md) | Use when the Postman CLI is missing or can't be installed, or when `postman` is "command not found". | postman | Apache-2.0 |
| [`collection-schema-v3`](.claude/skills/collection-schema-v3/SKILL.md) | Use when writing or debugging local Postman v3 collection, environment or globals files, including collection lint failures. | postman | Apache-2.0 |
| [`datasets`](.claude/skills/datasets/SKILL.md) | Use when creating or repairing dataset manifests, or when a collection needs queried or joined test inputs, a reusable named view, spreadsheet worksheet data, live database rows, or script access through pm.datasets(). | postman | Apache-2.0 |
| [`flows`](.claude/skills/flows/SKILL.md) | Use when running, deploying, or debugging an existing Postman Flow. | postman | Apache-2.0 |
| [`mcp-testing`](.claude/skills/mcp-testing/SKILL.md) | Use when checking, debugging or writing tests for an MCP server, local or remote, whoever built it. | postman | Apache-2.0 |
| [`performance-testing`](.claude/skills/performance-testing/SKILL.md) | Use when load-testing or benchmarking an API with concurrent virtual users and latency or error thresholds, or when importing or migrating a JMeter `.jmx` plan or a Gatling simulation (Java/Kotlin/Scala/JS/TS) into a Postman collection plus a `postman performance run` configuration. | postman | Apache-2.0 |
| [`postman-mcp-server`](.claude/skills/postman-mcp-server/SKILL.md) | Use when working through Postman MCP tools to inspect or change workspace resources, choose a targeted operation, or handle MCP limitations. | postman | Apache-2.0 |
| [`variables`](.claude/skills/variables/SKILL.md) | Use when parameterizing requests across environments, choosing variable scopes, chaining values in scripts, or referencing credentials without committing or exposing them. | postman | Apache-2.0 |
| [`webhook-testing`](.claude/skills/webhook-testing/SKILL.md) | Use when writing, debugging or testing code that receives HTTP callbacks (webhooks) from another system, or testing webhooks your API sends, whether or not Postman is mentioned. | postman | Apache-2.0 |
| [`workspaces`](.claude/skills/workspaces/SKILL.md) | Use when initializing Postman in a repository, binding it to a Postman workspace, interpreting what `postman init` did, or handling CLI-suggested actions for authentication, plan, credits, usage quota, or subscription restrictions. | postman | Apache-2.0 |

## LLM reliability

| Skill | What it does | Source | Licence |
|---|---|---|---|
| [`omniout`](.claude/skills/omniout/SKILL.md) | Use when building or fixing an app that calls LLM APIs and needs retries, timeouts, rate-limit handling or fallback to another model or provider. | omniout | MIT |

## Code discipline

| Skill | What it does | Source | Licence |
|---|---|---|---|
| [`ponytail`](.claude/skills/ponytail/SKILL.md) | Lazy senior dev mode: the smallest change that fully solves the task, and a reply a busy human understands in one read. | ponytail | MIT |
| [`ponytail-audit`](.claude/skills/ponytail-audit/SKILL.md) | Quality audit of a whole repo: bugs, security holes, what breaks under real load, risky code without tests, slow paths, and what to delete, merge or split. | ponytail | MIT |
| [`ponytail-debt`](.claude/skills/ponytail-debt/SKILL.md) | List every `shortcut:` comment (and older `ponytail:` ones) as a debt ledger. | ponytail | MIT |
| [`ponytail-gain`](.claude/skills/ponytail-gain/SKILL.md) | Show ponytail's measured savings (code, cost, speed) from the benchmark. | ponytail | MIT |
| [`ponytail-help`](.claude/skills/ponytail-help/SKILL.md) | Quick reference for ponytail levels, skills and commands. | ponytail | MIT |
| [`ponytail-review`](.claude/skills/ponytail-review/SKILL.md) | Quality review of a change: is the logic right, is it safe, does it hold under real load, is risky code tested, is it fast enough, and is every line needed. | ponytail | MIT |

## Documents & skill authoring

| Skill | What it does | Source | Licence |
|---|---|---|---|
| [`docx`](.claude/skills/docx/SKILL.md) | Use this skill whenever the user wants to create, read, edit, or manipulate Word documents (.docx) or Word templates (.dotx). | anthropic-skills | Apache-2.0 |
| [`pdf`](.claude/skills/pdf/SKILL.md) | Use this skill whenever the user wants to do anything with PDF files. | anthropic-skills | Apache-2.0 |
| [`pptx`](.claude/skills/pptx/SKILL.md) | Use this skill any time a .pptx or .potx file is involved in any way — as input, output, or both. | anthropic-skills | Apache-2.0 |
| [`skill-creator`](.claude/skills/skill-creator/SKILL.md) | Create new skills, modify and improve existing skills, and measure skill performance. | anthropic-skills | Apache-2.0 |
| [`xlsx`](.claude/skills/xlsx/SKILL.md) | Use this skill any time a spreadsheet file is the primary input or output. | anthropic-skills | Apache-2.0 |

## 3D assets (Meshy)

| Skill | What it does | Source | Licence |
|---|---|---|---|
| [`meshy-3d-generation`](.claude/skills/meshy-3d-generation/SKILL.md) | Create or edit digital 3D assets with Meshy: models, textures, rigging, animation, and reference images. | meshy-3d-agent | MIT |
| [`meshy-3d-printing`](.claude/skills/meshy-3d-printing/SKILL.md) | Generate or prepare models for physical 3D printing, including white or multicolor prints, Creative Lab products, sizing, and slicer handoff. | meshy-3d-agent | MIT |
| [`meshy-openclaw`](.claude/skills/meshy-openclaw/SKILL.md) | Create 3D models, textures, reference images, rigging and animation with Meshy, and prepare models for physical 3D printing: white or multicolor prints, Creative Lab products, sizing and slicer handoff. | meshy-3d-agent | MIT |

## Not included

These skills are available in the local Claude app but are **not redistributable** (marked "All rights reserved" by Anthropic, or shipped with no licence), or only work inside the Claude desktop app:

`built-in-browser`, `chrome-browser`, `computer-use`, `consolidate-memory`, `deep-research`, `docs`, `explain-usage`, `import-memory`, `morning`, `setup-claude`, `setup-cowork`.

Claude Code's built-in skills (`/code-review`, `/simplify`, `/init`, `/security-review` and others) are part of Claude Code itself and need no files.
