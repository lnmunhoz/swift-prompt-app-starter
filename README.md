# Swift prompt app starter

A SwiftUI starter for iPhone apps where you type or speak a prompt and a model answers. It gives you
the chat screen, a composer with a mic and a send button, saved conversations and a model behind a
small protocol. Replies stream in as text, and the model can also answer with a rich card that your
app defines.

- Apple's on-device model (Foundation Models) answers by default. It's free, private and works
  offline.
- Claude answers when the on-device model isn't there, if you add a key or a proxy.
- In DEBUG builds a fake "echo" model answers when neither is available, so the Simulator always
  replies.

iPhone only, iOS 26 or later, Swift 6.

<p>
  <img src="docs/empty-state.png" width="260" alt="The empty chat screen with example prompts and the composer">
  <img src="docs/reply-with-card.png" width="260" alt="A streamed reply with a note card">
</p>

## Start a new app from it

1. Click **Use this template** on GitHub, or clone it.
2. Install the tools: `brew install xcodegen swiftlint`. You also need Xcode 26 or later.
3. Run `make setup`. It asks for your Apple team ID, bundle ID prefix, Xcode and iPhone, and saves
   them in git-ignored files.
4. Run `make rename NAME="Recipe Box"`. The app is now called Recipe Box, with bundle ID
   `<your prefix>.recipebox`.
5. Run `make run`. The app opens in the iPhone 16 Pro Simulator. Use `SIM="iPhone 17"` for
   another one.

Then make it yours. These three files are all an app needs to change:

| File | What it holds |
|---|---|
| `PromptApp/App/AppConfig.swift` | The title, placeholder, empty-state text, example prompts and the model's instructions. |
| `PromptApp/Card/Card.swift` | The card the model can make. The sample is a note with a title, body and tags. |
| `PromptApp/Card/CardView.swift` | How that card looks in the chat. |

Change the icon in `art/icon/make.mjs`, then run `make icon`.

## Commands

| Command | What it does |
|---|---|
| `make setup` | One-time setup: signing, Xcode, iPhone and the pre-commit hook. |
| `make run` | Builds the app and launches it in the Simulator. |
| `make device` | Builds the app and installs it on the iPhone you picked in setup. |
| `make test` | Runs the unit tests and the UI test in the Simulator. |
| `make lint` | Runs swift-format and SwiftLint. The pre-commit hook runs it too. |
| `make format` | Fixes formatting in place. |
| `make rename NAME="…"` | Sets the app's name and the end of its bundle ID. |
| `make skills` | Updates the agent skills in `.agents/skills`. |
| `make icon` | Renders the app icon from `art/icon/make.mjs`. |

The Xcode project is generated from `project.yml` by XcodeGen and is git-ignored. Every `make`
command regenerates it, so edit `project.yml`, not the project.

## How a reply works

```mermaid
flowchart TD
    A["You type or speak a prompt"] --> B["ChatView saves your message and an empty reply"]
    B --> C["Generators.current() picks a model"]
    C -->|"Apple Intelligence on"| D["OnDeviceGenerator"]
    C -->|"else, Claude key or proxy set"| E["ClaudeGenerator"]
    C -->|"else, DEBUG build"| F["EchoGenerator"]
    D --> G["Streams ReplyEvent.text, and .card when the model calls the card tool"]
    E --> G
    F --> G
    G --> H["The reply fills in as it streams, and is saved with SwiftData"]
```

Every model conforms to `Generator` in `PromptApp/Generation/Generator.swift`. To add another
provider, write a type that conforms to it and add it to `Generators.current()`.

Both real models make cards through a tool. Apple's model calls `MakeCardTool`, whose arguments are
the `@Generable` `Card`. Claude calls a tool with the same name, whose input follows
`Card.jsonSchema`. When you change the card's fields, change `jsonSchema` to match.

## Using Claude

1. Copy `Config/Secrets.xcconfig.example` to `Config/Secrets.xcconfig`. The copy is git-ignored.
2. Put your API key in `CLAUDE_API_KEY`.
3. Run `make run` again.

The key is built into the app. Use it only for builds on your own devices. Before you ship, run a
small proxy that holds the key and forwards requests to `https://api.anthropic.com/v1/messages`,
then set `CLAUDE_PROXY_URL` instead of the key. The app then sends no key at all. The default model
is `claude-opus-5-5`; set `CLAUDE_MODEL` to change it.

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
PromptApp/
  App/          the app entry point and AppConfig
  Card/         the card the model can make, and its view
  Generation/   Generator, plus the on-device, Claude and echo generators
  Model/        Conversation and Message (SwiftData)
  Speech/       the mic: speech recognition and the audio session
  Views/        the chat screen, message rows, composer and conversation list
PromptAppTests/     unit tests (Swift Testing)
PromptAppUITests/   the type, send and reply flow, with the echo model
Config/             build settings; your own values go in git-ignored files
scripts/            what the make commands run
art/icon/           the app icon's source
```

## License

MIT. See [LICENSE](LICENSE). The bundled skills are MIT too, by their own authors; see
[THIRD_PARTY.md](THIRD_PARTY.md).
