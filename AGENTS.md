# Agent rules for this app

Read `README.md` first. It covers what the app does, the layout and the commands. `SPEC.md` lists
how each screen and button behaves.

## Keep SPEC.md current

- A change that adds or changes behaviour updates `SPEC.md` in the same change. Write what the
  screen or button now does, not how the code does it.
- Take removed behaviour out of `SPEC.md`.
- Read the screen's section in `SPEC.md` before you change the screen.

## Where things go

- App-specific words and prompts go in `PromptApp/App/AppConfig.swift`. Don't hard-code them in
  views.
- The card the model makes is `PromptApp/Card/Card.swift`, and its view is `CardView.swift`. When
  you change the card's fields, change `Card.jsonSchema` to match. Claude's tool uses it.
- A new model provider conforms to `Generator` and goes in `Generators.current()`. Views don't call
  a provider directly.

## Rules

- Edit `project.yml`, never `PromptApp.xcodeproj`. XcodeGen generates the project on every `make`.
- Build and run with `make run`. Run `make lint` before a commit; the pre-commit hook runs it too.
- Run `make test` before a commit, and after any change to `Generation/` or `Model/`.
- Swift 6 with main-actor isolation by default. Types used off the main actor (generators, `Card`,
  the speech callbacks) are marked `nonisolated`. Don't silence a concurrency error with
  `@unchecked Sendable` or `nonisolated(unsafe)` without a comment saying why it's safe.
- No blue. The tint is `.primary`; primary buttons are glass (`.buttonStyle(.glass)` or
  `.glassEffect`).
- Never commit `Config/Local.xcconfig`, `Config/Secrets.xcconfig` or `Local.mk`. They hold the
  team ID and API keys. The repo is public.
- To check a UI change, take a Simulator screenshot with `xcrun simctl io booted screenshot <file>`.

## Skills

Load the matching skill from `.agents/skills` before this kind of work:

- `swiftui-pro` for any view code or a SwiftUI review.
- `swiftdata-pro` for `Model/` or any `@Query`.
- `swift-concurrency` for a concurrency compiler error, actors or `Sendable`.
- `swift-testing-expert` for tests in `PromptAppTests`.

`make skills` updates them from their repos.
