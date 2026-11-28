import ChatFeature
import Generation
import Persistence
import SwiftData
import SwiftUI

@main
struct PromptApp: App {
    /// "system", "light" or "dark", kept across launches.
    @AppStorage("scheme") private var scheme = "system"

    /// UI tests start from an empty store each launch.
    private let container = ConversationStore.container(
        inMemory: ProcessInfo.processInfo.arguments.contains("-in-memory"))

    init() {
        #if DEBUG
            ModelSettings.Saved.setAsideForUITests()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ChatView(config: AppConfig.chat) {
                Generators.current(card: Card.self, instructions: AppConfig.instructions)
            } card: { payload in
                if let card = payload.decode(as: Card.self) {
                    CardView(card: card)
                }
            }
            // No blue: every tinted control is the label colour (white in dark, black in light).
            .tint(.primary)
            .preferredColorScheme(scheme == "light" ? .light : scheme == "dark" ? .dark : nil)
        }
        .modelContainer(container)
    }
}
