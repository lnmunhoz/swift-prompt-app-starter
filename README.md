<h1 align="center">Swift prompt app starter</h1>

<p align="center">
  A SwiftUI starter for iPhone apps where you type or speak a prompt and a model answers.<br>
  Chat, mic, streaming replies, rich cards and any model, ready to rename into your own app.
</p>

<p align="center">
  <img alt="iOS 26+" src="https://img.shields.io/badge/iOS-26%2B-000000?logo=apple&logoColor=white">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white">
  <img alt="SwiftUI" src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A0A0A">
  <img alt="MIT license" src="https://img.shields.io/badge/license-MIT-555555">
</p>

<p align="center">
  <img src="docs/screenshots/hero.jpg" alt="Four iPhone screens: the empty chat with example prompts, a conversation with a note card and a text answer, the same card in light mode, and the model picker with starred favorites">
</p>

## What you get

- **A chat screen.** The composer has a mic and a send button. Conversations are saved with
  SwiftData, and a list of past chats is one tap away.
- **Streaming replies that fade in.** New words sweep in at a steady pace, even when a model
  sends half a paragraph at once. Stop, retry, copy and a jump-to-bottom button are built in.
- **Rich cards.** The model can answer with a card your app defines, through a tool call. The
  sample card is a note with a title, a body and tags.
- **Any model.** Apple's on-device model answers by default: free, private and offline. Paste an
  OpenRouter key in Settings to use any model in OpenRouter's catalog, or build in a Claude key.
  [AnyLanguageModel](https://github.com/huggingface/AnyLanguageModel) talks to all of them through
  one API.
- **A model picker.** A chip under each reply names the model that answered. Tap it to switch.
  Search the catalog, filter to free models, and star favorites to keep them on top.
- **What it cost.** Each OpenRouter reply shows its price, and the title shows the chat's total.
- **Voice input.** Tap the mic and talk. Words appear in the box as you speak, and pauses don't
  stop it.
- **Tests and tooling.** Swift Testing for each module, UI tests for the main flows, swift-format
  and SwiftLint in a pre-commit hook, and `make` commands for everything.

In DEBUG builds, a fake "echo" model answers when no other model can, so the Simulator always
replies. iPhone only, iOS 26 or later, Swift 6.

## Screens

<table>
  <tr>
    <td align="center" width="33%"><img src="docs/screenshots/empty-dark.png" width="240" alt="The empty chat with three example prompts"><br><sub>Example prompts to start</sub></td>
    <td align="center" width="33%"><img src="docs/screenshots/chat-dark.png" width="240" alt="A conversation with a note card, a text answer and the model chip under each reply"><br><sub>Cards, streamed text and the model chip</sub></td>
    <td align="center" width="33%"><img src="docs/screenshots/card-light.png" width="240" alt="A note card in light mode"><br><sub>Light mode follows the system</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/models-dark.png" width="240" alt="The model picker with three starred favorites, the on-device model and the OpenRouter catalog"><br><sub>Model picker with favorites</sub></td>
    <td align="center"><img src="docs/screenshots/settings-dark.png" width="240" alt="Settings with the answerer switch, OpenRouter key, model, test message and theme"><br><sub>Settings: key, model, test message</sub></td>
    <td></td>
  </tr>
</table>

## Start a new app from it

1. Click **Use this template** on GitHub, or clone it.
2. Install the tools: `brew install xcodegen swiftlint`. You also need Xcode 26.4 or later. The
   first build downloads the Swift packages, which takes a few minutes.
3. Run `make setup`. It asks for your Apple team ID, bundle ID prefix, Xcode and iPhone, and saves
   them in git-ignored files.
4. Run `make rename NAME="Recipe Box"`. The app is now called Recipe Box, with bundle ID
   `<your prefix>.recipebox`.
5. Run `make run`. The app opens in the iPhone 16 Pro Simulator. Use `SIM="iPhone 17"` for
   another one.

Then make it yours. The app target holds only what makes it that app, and these three files are
all it needs to change:

| File | What it holds |
|---|---|
| `PromptApp/App/AppConfig.swift` | The title, placeholder, empty-state text, example prompts and the model's instructions. |
| `PromptApp/Card/Card.swift` | The card the model can make. The sample is a note with a title, body and tags. |
| `PromptApp/Card/CardView.swift` | How that card looks in the chat. |

Everything else (the chat, mic, history and models) lives in `Packages/PromptKit` and stays the
same from app to app.

Change the icon in `art/icon/make.mjs`, then run `make icon`.

## Commands

| Command | What it does |
|---|---|
| `make setup` | One-time setup: signing, Xcode, iPhone and the pre-commit hook. |
| `make run` | Builds the app and launches it in the Simulator. |
| `make device` | Builds the app and installs it on the iPhone you picked in setup. |
| `make test` | Runs the package's tests, the app's tests and the UI tests in the Simulator. |
| `make lint` | Runs swift-format and SwiftLint. The pre-commit hook runs it too. |
| `make format` | Fixes formatting in place. |
| `make rename NAME="…"` | Sets the app's name and the end of its bundle ID. |
| `make skills` | Updates the agent skills in `.agents/skills`. |
| `make icon` | Renders the app icon from `art/icon/make.mjs`. |

The Xcode project is generated from `project.yml` by XcodeGen and is git-ignored. Every `make`
command regenerates it, so edit `project.yml`, not the project.

The first time you build in Xcode itself, it asks you to trust the `AnyLanguageModelMacros` macro
(it's what makes `@Generable` work). Click **Trust & Enable**. The `make` commands skip that check.

## How it's built

```mermaid
flowchart TD
    App["PromptApp target: AppConfig, Card, CardView, icon"] --> Chat["ChatFeature: chat screen, message rows, conversation list"]
    App --> Gen
    Chat --> UI["DesignSystem: composer, typing dots"]
    Chat --> Mic["Mic: speech recognition, audio session"]
    Chat --> Store["Persistence: Conversation, Message (SwiftData)"]
    Chat --> Gen["Generation: Generator, models, CardContent"]
    Store --> Gen
    Gen --> ALM["AnyLanguageModel: on-device, Claude, OpenRouter"]
```

Each box under the app is a target in `Packages/PromptKit/Package.swift`. A target can only import
the targets it lists, so the compiler keeps these lines. Each one has its own tests in
`Packages/PromptKit/Tests`.

The rules the code follows:

- **Views read state from `@Observable` models and SwiftData.** There's no view model per screen.
  Add one when a screen's logic grows past what reads well in the view.
- **Dependencies come in through `init`.** `ChatView` gets its words, its model picker and its card
  view from the app. Previews and tests pass their own.
- **The app's card is the one seam.** `Generation` knows cards only through `CardContent`, and
  passes them on as a `CardPayload`. The app turns a payload back into its `Card` to show it.
- **Navigation:** today there's one screen and a sheet. When an app gets a second screen, add an
  `@Observable` router with a `path: [Route]` and put it in the environment.

## How a reply works

```mermaid
flowchart TD
    A["You type or speak a prompt"] --> B["ChatView saves your message and an empty reply"]
    B --> C["Generators.current() picks a model"]
    C -->|"OpenRouter picked in Settings"| F
    C -->|"Apple Intelligence on"| D["On-device"]
    C -->|"else, Claude key or proxy set"| E["Claude"]
    C -->|"else, OpenRouter key set"| F["OpenRouter"]
    C -->|"else, DEBUG build"| G["EchoGenerator"]
    D --> H["ModelGenerator: one AnyLanguageModel session with the card tool"]
    E --> H
    F --> H
    H --> I["Streams ReplyEvent.text, and .card when the model calls the card tool"]
    G --> I
    I --> J["The reply fills in as it streams, and is saved with SwiftData"]
```

Every model is a `ModelGenerator` around an AnyLanguageModel `LanguageModel`. The earlier messages
go in as the session's transcript. To add another provider that AnyLanguageModel supports (Gemini,
Ollama, a model on the device with MLX), add a function to `Generators` like `claude` and try it in
`Generators.current()`. For anything else, conform to `Generator`.

Every model makes cards through the same tool, whose arguments are the `@Generable` `Card`. When
you change the card's fields, the tool changes with them.

## Using a cloud model

The quickest way: open Settings (the gear), paste an OpenRouter key from
[openrouter.ai/keys](https://openrouter.ai/keys), pick a model from the catalog and tap "Send a
test message". The key stays in the device's Keychain. Free models (tagged "Free") cost nothing.
In the chat, the chip under a reply opens the same catalog, so you can switch models mid-chat.

To build a key into the app instead, or to use Claude:

1. Copy `Config/Secrets.xcconfig.example` to `Config/Secrets.xcconfig`. The copy is git-ignored.
2. Put a key in `CLAUDE_API_KEY` or `OPENROUTER_API_KEY`. With both set, Claude answers.
3. Run `make run` again.

The key is built into the app. Use it only for builds on your own devices. Before you ship, run a
small proxy that holds the Claude key and forwards `/v1/messages` to `https://api.anthropic.com`,
then set `CLAUDE_PROXY_URL` instead of the key. The app then sends no key at all. The default
Claude model is `claude-opus-5-5`; set `CLAUDE_MODEL` to change it. OpenRouter uses
`openrouter/auto` unless you set `OPENROUTER_MODEL`.

## The mic

Tap the mic to start listening and tap it again to stop. The words appear in the box as you speak,
and pauses don't stop it. What you said stays in the box for you to edit and send. Speech
recognition runs on the device when the language supports it. In the Simulator it depends on your
Mac's microphone, so test voice on an iPhone.

## Agent skills

`.agents/skills` holds four skills for AI coding agents (Claude Code, Codex, Gemini CLI and
others). Claude Code reads them through the symlinks in `.claude/skills`.

| Skill | Use it for |
|---|---|
| swiftui-pro | Writing and reviewing SwiftUI. |
| swiftdata-pro | The SwiftData models and queries. |
| swift-concurrency | Swift 6 concurrency errors, actors and `Sendable`. |
| swift-testing-expert | Writing tests with Swift Testing. |

`AGENTS.md` has the project's rules for agents. `CLAUDE.md` only imports it. Where each skill comes
from, and its license, is in [THIRD_PARTY.md](THIRD_PARTY.md).

## Layout

```
PromptApp/                what makes this app: AppConfig, Card, CardView, the entry point
Packages/PromptKit/
  Sources/ChatFeature/    the chat screen, message rows, conversation list
  Sources/DesignSystem/   the composer and other shared views
  Sources/Mic/            speech recognition and the audio session
  Sources/Persistence/    Conversation and Message (SwiftData)
  Sources/Generation/     Generator, the models, CardContent and CardPayload
  Tests/                  one test target per module (Swift Testing)
PromptAppTests/           tests for this app's card and config
PromptAppUITests/         the type, send and reply flow, with the echo model
Config/                   build settings; your own values go in git-ignored files
scripts/                  what the make commands run
art/icon/                 the app icon's source
```

## License

MIT. See [LICENSE](LICENSE). The bundled skills are MIT too, by their own authors; see
[THIRD_PARTY.md](THIRD_PARTY.md).
