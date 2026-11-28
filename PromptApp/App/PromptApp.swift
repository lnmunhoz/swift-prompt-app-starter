import SwiftData
import SwiftUI

@main
struct PromptApp: App {
    /// "system", "light" or "dark", kept across launches.
    @AppStorage("scheme") private var scheme = "system"

    private let container: ModelContainer = {
        // UI tests start from an empty store each launch.
        let inMemory = ProcessInfo.processInfo.arguments.contains("-in-memory")
        // On a fresh install this folder doesn't exist yet, and Core Data logs a long error
        // before it makes the folder itself.
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        let configuration = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: Conversation.self, Message.self, configurations: configuration)
        } catch {
            fatalError("Couldn't open the conversation store: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ChatView()
                // No blue: every tinted control is the label colour (white in dark, black in light).
                .tint(.primary)
                .preferredColorScheme(scheme == "light" ? .light : scheme == "dark" ? .dark : nil)
        }
        .modelContainer(container)
    }
}
