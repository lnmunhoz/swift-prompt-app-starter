import Generation

/// The rich reply this app can give: here, a note. Replace it with your app's own (a recipe, a
/// workout, a flashcard). Every model fills it through the `toolName` tool, whose arguments are
/// these `@Generable` fields and their guides.
@Generable(description: "A short note the person asked for")
nonisolated struct Card {
    @Guide(description: "A short title, two to six words")
    var title: String

    @Guide(description: "The note itself, one to four sentences")
    var body: String

    @Guide(description: "Up to three one-word tags", .maximumCount(3))
    var tags: [String]
}

// The card's names, kept out of the struct: @Generable would read them as fields the model fills.
extension Card: CardContent {
    static let kindName = "note"
    static let toolName = "makeNote"
    static let toolDescription =
        "Saves a note and shows it as a card. Use it only when the message asks to write, save, note or make a note. Never use it to answer a question."
    static let example = Card(title: "Dentist", body: "Tomorrow at 9. Bring the insurance card.", tags: ["health"])

    var summary: String { title }
}
