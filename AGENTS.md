# Agent rules for this app

Read `README.md` first. It covers what the app does, the layout and the commands. `SPEC.md` lists
how each screen and button behaves.

## Keep SPEC.md current

- A change that adds or changes behaviour updates `SPEC.md` in the same change. Write what the
  screen or button now does, not how the code does it.
- Take removed behaviour out of `SPEC.md`.
- Read the screen's section in `SPEC.md` before you change the screen.

## Where things go

- The app target (`PromptApp/`) holds only what makes this app: `AppConfig.swift` (words, examples,
  the model's instructions), `Card/Card.swift` and `Card/CardView.swift`. Don't hard-code app words
  in the package.
- Shared code goes in `Packages/PromptKit`, in the target that owns it: `ChatFeature` (screens),
  `DesignSystem` (reusable views), `Mic`, `Persistence` (SwiftData) or `Generation` (models). A new
  screen with its own logic gets its own feature target. Add a dependency to `Package.swift` only
  when the code needs it; don't import around it.
- `Generation` knows the app's card only through `CardContent`. Don't import the app's `Card` into
  the package.
- A new model provider that AnyLanguageModel supports is a function in `Generators` and a line in
  `Generators.current()`. Anything else conforms to `Generator`. Views don't call a provider
  directly.
- Settings the person changes live in `ModelSettings.current()`: the API key in the Keychain
  (`KeyStore`), everything else in UserDefaults under `ModelSettings.Saved` keys. Views write them
  with `@AppStorage` and the same keys; generators read them on each send. A new saved setting also
  goes in the key list of `Saved.setAsideForUITests`, so UI tests don't change the person's copy.
- Only `Generation/FoundationModelsErrors.swift` imports `FoundationModels`. AnyLanguageModel has
  types with the same names, so the two never share a file.
- State: `@Observable` models and SwiftData, read by views. Dependencies come in through `init`.
  No view model per screen unless the logic needs one.

## Rules

- Edit `project.yml`, never `PromptApp.xcodeproj`. XcodeGen generates the project on every `make`.
- Build and run with `make run`. Run `make lint` before a commit; the pre-commit hook runs it too.
- Run `make test` before a commit, and after any change to `Generation` or `Persistence`.
- Swift 6 with main-actor isolation by default. The `Generation` target is nonisolated by default;
  the other targets and the app are main-actor by default, and mark off-main types (`Card`, the
  speech callbacks) `nonisolated`. Don't silence a concurrency error with
  `@unchecked Sendable` or `nonisolated(unsafe)` without a comment saying why it's safe.
- No blue. The tint is `.primary`; primary buttons are glass (`.buttonStyle(.glass)` or
  `.glassEffect`).
- Never commit `Config/Local.xcconfig`, `Config/Secrets.xcconfig` or `Local.mk`. They hold the
  team ID and API keys. The repo is public.
- To check a UI change, take a Simulator screenshot with `xcrun simctl io booted screenshot <file>`.

## Skills

Load the matching skill from `.agents/skills` before this kind of work:

- `swiftui-pro` for any view code or a SwiftUI review.
- `swiftdata-pro` for `Persistence` or any `@Query`.
- `swift-concurrency` for a concurrency compiler error, actors or `Sendable`.
- `swift-testing-expert` for tests in `Packages/PromptKit/Tests` or `PromptAppTests`.

`make skills` updates them from their repos.
