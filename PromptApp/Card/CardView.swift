import SwiftUI

/// How a `Card` looks in the chat. Replace it along with `Card`.
struct CardView: View {
    let card: Card

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(card.title, systemImage: "note.text")
                .font(.headline)
            Text(card.body)
                .font(.body)
                .foregroundStyle(.secondary)
            if !card.tags.isEmpty {
                HStack(spacing: 6) {
                    ForEach(card.tags, id: \.self) { tag in
                        Text(tag)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(.primary.opacity(0.08)))
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("card")
    }
}

#Preview {
    CardView(card: Card(title: "Dentist", body: "Tomorrow at 9. Bring the insurance card.", tags: ["health"]))
        .padding()
}
