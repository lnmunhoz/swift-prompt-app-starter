import Foundation
import FoundationModels

/// The rich reply this app can give: here, a note. Replace it with your app's own (a recipe, a
/// workout, a flashcard), and keep the four statics and `jsonSchema` in step with the fields.
///
/// Apple's model fills it through `@Generable`; Claude fills it through a tool whose input follows
/// `jsonSchema`. Both call the tool `toolName`.
@Generable(description: "A short note the person asked for")
nonisolated struct Card: Codable, Equatable, Sendable {
    @Guide(description: "A short title, two to six words")
    var title: String

    @Guide(description: "The note itself, one to four sentences")
    var body: String

    @Guide(description: "Up to three one-word tags", .maximumCount(3))
    var tags: [String]

    /// What one card is called in messages to the person.
    static let kindName = "note"
    /// The tool the model calls to make a card.
    static let toolName = "makeNote"
    static let toolDescription =
        "Saves a note and shows it as a card. Use it only when the message asks to write, save, note or make a note. Never use it to answer a question."

    /// The same fields as JSON Schema, for Claude's tool definition.
    static let jsonSchema = """
        {
          "type": "object",
          "properties": {
            "title": {"type": "string", "description": "A short title, two to six words"},
            "body": {"type": "string", "description": "The note itself, one to four sentences"},
            "tags": {"type": "array", "items": {"type": "string"}, "maxItems": 3,
                     "description": "Up to three one-word tags"}
          },
          "required": ["title", "body", "tags"],
          "additionalProperties": false
        }
        """
}
