import SwiftUI

struct OptionRowView: View {
    let option: AnswerOption
    let state: OptionFeedbackState
    let strings: LocalizedStrings
    let isLocked: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: iconName)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(stateTint ?? .secondary)
                    .frame(width: 24, height: 24)
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(option.answerNumber))")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(stateTint ?? .secondary)

                        Text(option.phrase)
                            .font(.body)
                            .foregroundStyle(state == .dimmedIncorrect ? .secondary : .primary)
                            .multilineTextAlignment(.leading)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let badgeText, let stateTint {
                        Text(badgeText)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(stateTint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(stateTint.opacity(0.12), in: Capsule())
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background(backgroundColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: stateTint == nil ? 1 : 1.5)
            )
            .opacity(state == .dimmedIncorrect ? 0.55 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .accessibilityElement(children: .combine)
    }

    private var stateTint: Color? {
        switch state {
        case .neutral, .dimmedIncorrect: return nil
        case .selected: return .accentColor
        case .correctSelected: return .green
        case .missedCorrect: return .orange
        case .wrongSelected: return .red
        }
    }

    private var iconName: String {
        switch state {
        case .neutral, .dimmedIncorrect: return "square"
        case .selected: return "checkmark.square.fill"
        case .correctSelected: return "checkmark.circle.fill"
        case .missedCorrect: return "exclamationmark.circle.fill"
        case .wrongSelected: return "xmark.circle.fill"
        }
    }

    private var backgroundColor: Color {
        guard let stateTint else {
            return Color(.secondarySystemGroupedBackground)
        }
        return stateTint.opacity(state == .selected ? 0.08 : 0.09)
    }

    private var borderColor: Color {
        stateTint ?? Color(.separator).opacity(0.45)
    }

    private var badgeText: String? {
        switch state {
        case .correctSelected: return strings.badgeCorrect
        case .missedCorrect: return strings.badgeMissed
        case .wrongSelected: return strings.badgeWrong
        default: return nil
        }
    }
}
