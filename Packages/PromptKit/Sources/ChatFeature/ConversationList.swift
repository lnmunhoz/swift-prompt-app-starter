import Persistence
import SwiftData
import SwiftUI

/// Every saved conversation, newest first. Tap one to open it, swipe to delete.
struct ConversationList: View {
    @Binding var selection: Conversation?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Conversation.updatedAt, order: .reverse) private var conversations: [Conversation]

    var body: some View {
        NavigationStack {
            Group {
                if conversations.isEmpty {
                    ContentUnavailableView(
                        "No Conversations Yet", systemImage: "bubble.left.and.bubble.right",
                        description: Text("Send a message and it shows up here."))
                } else {
                    List {
                        ForEach(conversations) { conversation in
                            Button {
                                selection = conversation
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(conversation.title).font(.body).lineLimit(1)
                                    HStack(spacing: 4) {
                                        Text(conversation.updatedAt, format: .relative(presentation: .named))
                                        if let cost = conversation.totalCost, cost > 0 {
                                            Text("· \(CostText.dollars(cost))")
                                        }
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                            }
                            .foregroundStyle(.primary)
                        }
                        .onDelete(perform: delete)
                    }
                }
            }
            .navigationTitle("Conversations")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("New Chat", systemImage: "square.and.pencil") {
                        selection = nil
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            let conversation = conversations[index]
            if selection == conversation { selection = nil }
            context.delete(conversation)
        }
        try? context.save()
    }
}
