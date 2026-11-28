# How the app behaves

Each screen and button, as user stories, with the exact behaviour and on-screen text. Update this
file in the same change as the behaviour. When you start an app from this template, replace the
sample wording with your app's own.

## Chat screen

**As you, I open the app and see what I can ask.**
- With no conversation open, the title is `AppConfig.chat.title`. The empty state shows
  its `emptyTitle`, `emptyMessage` and one glass button per example prompt.
- Tapping an example puts its text in the box. It doesn't send it.

**As you, I send a prompt and watch the answer arrive.**
- Send is enabled once the box has text. Return on the keyboard also sends.
- My message appears in a bubble on the right, and the box clears.
- The reply appears on the left. Three breathing dots show until the first words arrive, then the
  text fills in as the model writes it. New words fade in at a steady pace, sweeping left to right.
  When the model sends a big burst at once, the reveal speeds up to catch up within about a second,
  so text never pops in all at once, including when the reply finishes.
- Sending scrolls the thread to the bottom, so my message and the reply's dots are always in view
  above the composer, even in a long thread and with the keyboard up.
- While the reply streams, the thread follows the newest words as long as I'm at the bottom. If I
  scroll up to read, it stays where I am.
- Away from the bottom, a round arrow button shows above the composer. Tapping it scrolls to the
  newest message, and the button goes away.
- While a reply is streaming, send turns into a stop button. Stop ends the reply: the words so far
  stay, and a reply stopped before any words disappears. Send comes back.
- I can select and copy my messages. Long-pressing a reply shows Copy.

**As you, I see which model answered and switch it.**
- Under each reply, a small chip names the model that answered, with a sparkle and a down arrow:
  the catalog's short name for an OpenRouter model ("Nemotron 3.5 Super", without the maker or
  "(free)"), or "On-device" or "Claude". Before the catalog loads it shows the short id
  ("nemotron-3.5-super").
- Tapping the chip opens the model picker as a half-height sheet (drag up for full height) with a
  close button. Its first section, "On this iPhone", has "Automatic" (Apple's on-device model when
  it's on). The "OpenRouter" section has "Auto" and then the whole catalog, as in Settings.
- Picking an OpenRouter model switches "Who answers" to OpenRouter and saves the model. Picking
  Automatic switches back. Either closes the sheet and applies to my next message.
- Without an OpenRouter key, the OpenRouter section's footer says "Paste your OpenRouter key in
  Settings to use these."

**As you, I see what a chat cost.**
- When the model is priced (an OpenRouter model), each reply shows what it cost next to its model
  chip, such as "$0.0012", or "Free" for a free model. Small amounts keep two significant digits.
- Under the conversation's title, just the total: "$0.0024", or "$0.00" when every priced reply was
  free. (Lucas: "Instead of this text, just show the dollar amount.")
- The cost is what OpenRouter says it charged for the reply, every request and web search
  included. When a response doesn't say, it's worked out from the tokens at the model's catalog
  prices, and `openrouter/auto` (no fixed price) then shows no cost.
- Apple's on-device model is free and shows no cost.
- The first message starts a conversation titled with that message, cut to 40 characters.

**As you, I ask for a card and get one.**
- When I ask for the app's kind of card (in the sample, a note), the reply shows the card under its
  text: a title, the body and up to three tags.
- Questions that don't ask for one get a text answer and no card.

**As you, I see what went wrong.**
- When no model can answer, the reply says why, with a warning icon. Examples: "Turn on Apple
  Intelligence in Settings to get answers." or "Claude didn't accept the API key. Check
  Config/Secrets.xcconfig."
- The last reply, when it failed, has a "Try again" button. It removes the failed reply and asks
  the model again with the same conversation.
- Failed replies aren't sent to the model as part of the conversation's history.

**As you, I start over.**
- The composer's + opens a new, empty conversation. It's saved once I send its first message.

## Mic

**As you, I speak instead of typing.**
- Tapping the mic starts listening. The mic turns into a moving waveform, send hides, and the box
  shows "Listening…" until words arrive.
- Words appear in the box as I speak, each fading in. Pauses don't stop listening.
- Tapping the waveform stops. What I said stays in the box, after anything I had typed, for me to
  edit and send.
- The first tap asks for microphone and speech recognition permission. If I refuse, a line under the
  composer says "Allow the microphone and speech recognition in Settings to speak a prompt."

## Conversation list

**As you, I go back to an earlier conversation.**
- The list button at the top left opens every conversation, newest first, with how long ago each
  was last used and, when it cost something, the total ("· $0.0024").
- Tapping one opens it. Swiping one deletes it.
- "New Chat" opens a new, empty conversation.

## Settings

**As you, I open Settings.**
- The gear button at the top right opens Settings as a sheet. Done closes it.

**As you, I choose who answers.**
- "Who answers" has two choices: Automatic and OpenRouter. Automatic is the default.
- Automatic's footer says "Apple's on-device model when Apple Intelligence is on: free, private,
  offline." OpenRouter's says "Any model on OpenRouter, with your key. OpenRouter bills your
  account."
- The choice takes effect on the next message I send, and is kept across launches.

**As you, I paste my OpenRouter key.**
- The OpenRouter section has a key field (hidden as I type) and a paste button. Its placeholder is
  "API key (sk-or-…)", or "Set in Secrets.xcconfig" when the build has a key.
- Pasting a key into an empty field switches "Who answers" to OpenRouter.
- The key is saved in the Keychain on this device only, as soon as I paste or type it. The footer
  says "The key stays in this iPhone's Keychain and is only sent to OpenRouter."
- "Get a key at openrouter.ai" opens openrouter.ai/keys.
- A key I paste is used instead of one from `Config/Secrets.xcconfig`. Clearing the field goes back
  to the built-in one.

**As you, I pick any OpenRouter model.**
- The Model row shows the model's id, `openrouter/auto` by default. Tapping it opens OpenRouter's
  whole catalog, by name. Each row has a tile with the maker's first letter, the model's short
  name, a "Free" tag on free models, and under it the maker and, for paid models, the price:
  "Google · $0.3 in, $2.5 out per 1M".
- The first row is "Auto" ("OpenRouter picks a model for each message"). It hides while I search or
  filter.
- I can search by name or id. Every word I type has to appear, in any order, and how I type it
  doesn't matter: "gemini 3.8", "Gemini3.8", "gemini-3.8" and "3,8 gemini" all find "Gemini 3.8
  Flash". Autocorrect is off in the search field. "Free only" shows just the free models.
- Tapping a model picks it, switches "Who answers" to OpenRouter, shows a checkmark next to it, and
  goes back to Settings. The choice is kept across launches.
- Each catalog model has a star on the right. Tapping it (or swiping the row right) stars the model:
  it moves to a "Favorites" section at the top, above everything else, in the order I starred
  them. Tapping the filled star unstars it. Favorites are kept across launches, and search and
  "Free only" filter them too. The picker opened from the chat has the same stars.
  (Lucas: "favorite (star) my favorite models so they show on top always".)
- While the catalog loads, a spinner shows. Without the internet it says "No models" with a "Try
  again" button.

**As you, I let the model search the web.** (Lucas: "providers that have their own online search,
can you enable that so I can like just toggle that on and off".)
- The picker's first row is a "Search the web" switch, off by default and kept across launches. It
  shows in Settings' picker, and in the chat's picker when OpenRouter answers. It hides while I
  search the catalog.
- On, the model searches the web when a question needs it, at most three times a reply, and
  answers with what it found. OpenRouter runs the search: with the provider's own search (Google
  for Gemini, OpenAI for GPT, Anthropic for Claude, xAI for Grok, Perplexity) when the provider
  serving the model has one, otherwise with Exa.
- The note under the switch says how the picked model searches: "Gemini 3.8 Flash searches with
  Google's own search when a question needs it.", "DeepSeek Flash Latest has no search of its own,
  so OpenRouter searches with Exa (about $0.007 a search).", or that it uses its provider's search
  when OpenRouter sends it there and Exa elsewhere. Before that's known, and for Auto, it says
  "The model searches when a question needs it." Searches cost extra, and the reply's cost
  includes them.
- Apple's on-device model and Claude from Secrets.xcconfig don't search.

**As you, I check that it works before I chat.**
- "Send a test message" asks whoever answers in chat to "Say hello in five words." Dots show while
  it waits, then the answer, with the model's name above it.
- If it fails, the error shows with a warning icon, the same words a failed chat reply would use.
- Changing the key, the model or who answers clears the last test.

**As you, I pick light or dark.**
- The Appearance section has Theme: System, Light and Dark. The choice is kept across launches.

## Models

**As you, I get an answer wherever I run the app.**
- When I picked OpenRouter in Settings, the OpenRouter model I picked answers, even when Apple's
  model is there. Without a key, the reply says "Paste your OpenRouter API key in Settings first."
- On Automatic, Apple's on-device model answers when Apple Intelligence is on. In the Simulator it uses the
  Mac's model, when the Mac has Apple Intelligence on.
- If Apple's model fails before any words arrive, it tries once more. If that fails too, the reply
  says "The on-device model couldn't answer. Try again."
- Both models are told the date, time and time zone, so "What day is today?" and "What time is
  it?" get the right answer.
- Every model is told which model it is (the OpenRouter id, such as
  `~deepseek/deepseek-flash-latest`), so "Which model are you?" gets the right answer. Without
  this, DeepSeek said it was Claude. OpenRouter's Auto isn't told, because it picks a model for
  each message.
- Otherwise Claude answers, when a key or proxy is set in `Config/Secrets.xcconfig`.
- Otherwise an OpenRouter model answers, when an OpenRouter key is set there or in Settings.
- Every model sees the earlier messages of the conversation, up to `historyLimit`.
- When a cloud model fails, the reply says why: "Claude didn't accept the API key. Check
  Config/Secrets.xcconfig.", "Claude needs the internet. Check the connection." or "Claude couldn't
  answer. Try again." (with OpenRouter's name for OpenRouter).
- Otherwise, in DEBUG builds, the echo model answers "Echo: " plus my prompt, and makes a card when
  the prompt mentions a note. DEBUG builds show which model answered under each reply.
