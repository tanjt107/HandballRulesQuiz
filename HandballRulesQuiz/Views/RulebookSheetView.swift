import SwiftUI

struct RulebookSheetView: View {
    let reference: ResolvedRuleReference
    let entries: [RulebookEntry]
    let edition: String
    let strings: LocalizedStrings

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if entries.isEmpty {
                        ContentUnavailableView(
                            strings.ruleNotFoundTitle,
                            systemImage: "book.closed",
                            description: Text(reference.displayLabel)
                        )
                        .padding(.top, 32)
                    } else {
                        ForEach(entries) { entry in
                            entryCard(entry)
                        }

                        if !edition.isEmpty {
                            Text(edition)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 4)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(reference.displayLabel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(strings.done) {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func entryCard(_ entry: RulebookEntry) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.sectionTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Text(entry.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(entry.paragraphs.enumerated()), id: \.offset) { index, paragraph in
                    let isHighlighted = shouldHighlight(
                        paragraph: paragraph,
                        index: index,
                        target: reference.highlightTarget
                    )

                    if isHighlighted {
                        HStack(alignment: .top, spacing: 10) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color.accentColor)
                                .frame(width: 3)

                            Text(paragraph)
                                .font(.body)
                                .foregroundStyle(.primary)
                                .lineSpacing(5)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 8)
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            Color.accentColor.opacity(0.10),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                    } else {
                        Text(paragraph)
                            .font(.body)
                            .foregroundStyle(.primary)
                            .lineSpacing(5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .quizCardStyle()
    }

    private func shouldHighlight(paragraph: String, index: Int, target: HighlightTarget?) -> Bool {
        guard let target else { return false }
        let trimmed = paragraph.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()

        switch target {
        case .subItem(let key):
            let k = key.lowercased()
            return lower.hasPrefix("\(k).")
                || lower.hasPrefix("\(k))")
                || lower.hasPrefix("(\(k))")
                || lower.hasPrefix("（\(k)）")
        case .comment:
            return lower.hasPrefix("comment:") || trimmed.hasPrefix("註釋") || trimmed.hasPrefix("註 釋")
        case .note:
            return lower.hasPrefix("note:") || trimmed.hasPrefix("附註") || trimmed.hasPrefix("附 註")
        case .paragraph(let oneBased):
            return index == oneBased - 1
        }
    }
}

struct ReferenceChipFlowLayout: Layout {
    var horizontalSpacing: CGFloat = 8
    var verticalSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxRowWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0, currentX + size.width > maxWidth {
                currentX = 0
                currentY += rowHeight + verticalSpacing
                rowHeight = 0
            }
            maxRowWidth = max(maxRowWidth, currentX + size.width)
            currentX += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: maxRowWidth, height: currentY + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX, currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + verticalSpacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(size)
            )
            currentX += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
