# How the app behaves

Each screen and button, as user stories, with the exact behaviour and on-screen text. Update this
file in the same change as the behaviour. When you start an app from this template, replace the
sample wording with your app's own.

## Chat screen

**As you, I open the app and see what I can ask.**
- With no conversation open, the title is `AppConfig.title`. The empty state shows
  `AppConfig.emptyTitle`, `AppConfig.emptyMessage` and one glass button per example prompt.
- Tapping an example puts its text in the box. It doesn't send it.

**As you, I send a prompt and watch the answer arrive.**
- Send is enabled once the box has text. Return on the keyboard also sends.
- My message appears in a bubble on the right, and the box clears.
- The reply appears on the left. Three breathing dots show until the first words arrive, then the
  text fills in as the model writes it.
- While a reply is streaming, send is disabled.
- The first message starts a conversation titled with that message, cut to 40 characters.

**As you, I ask for a card and get one.**
- When I ask for the app's kind of card (in the sample, a note), the reply shows the card under its
  text: a title, the body and up to three tags.
- Questions that don't ask for one get a text answer and no card.

**As you, I see what went wrong.**
- When no model can answer, the reply says why, with a warning icon. Examples: "Turn on Apple
  Intelligence in Settings to get answers." or "Claude didn't accept the API key."
- Failed replies aren't sent to the model as part of the conversation's history.

**As you, I start over.**
- The composer's + opens a new, empty conversation. It's saved once I send its first message.

**As you, I pick light or dark.**
- The moon button opens a menu with System, Light and Dark. The choice is kept across launches.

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
  was last used.
- Tapping one opens it. Swiping one deletes it.
- "New Chat" opens a new, empty conversation.

## Models

**As you, I get an answer wherever I run the app.**
- Apple's on-device model answers when Apple Intelligence is on. In the Simulator it uses the
  Mac's model, when the Mac has Apple Intelligence on.
- If Apple's model fails before any words arrive, it tries once more. If that fails too, the reply
  says "The on-device model couldn't answer. Try again."
- Both models are told the date, time and time zone, so "What day is today?" and "What time is
  it?" get the right answer.
- Otherwise Claude answers, when a key or proxy is set in `Config/Secrets.xcconfig`.
- Otherwise, in DEBUG builds, the echo model answers "Echo: " plus my prompt, and makes a card when
  the prompt mentions a note. DEBUG builds show which model answered under each reply.
