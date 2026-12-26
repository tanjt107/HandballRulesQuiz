import SwiftUI

struct RuleSelectionView: View {
    @Bindable var viewModel: QuizViewModel
    @State private var draftSelection: Set<String> = []
    @State private var didInitialize = false

    private var allRuleNumbers: Set<String> {
        Set(viewModel.ruleCategories.map(\.ruleNumber))
    }

    private var draftQuestionCount: Int {
        viewModel.questionCount(for: draftSelection)
    }

    var body: some View {
        if let strings = viewModel.strings {
            List {
                Section {
                    HStack(spacing: 12) {
                        Button {
                            draftSelection = allRuleNumbers
                            viewModel.updateSelectedRules(draftSelection)
                        } label: {
                            Text(strings.selectAll)
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(draftSelection.count == viewModel.ruleCategories.count)

                        Button {
                            draftSelection = []
                        } label: {
                            Text(strings.clearAll)
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(draftSelection.isEmpty)
                    }
                    .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                } footer: {
                    if draftSelection.isEmpty {
                        Text(strings.selectAtLeastOneRuleHint)
                            .foregroundStyle(.orange)
                    } else {
                        Text(
                            strings.ruleSelectionFooter(
                                selectedCount: draftSelection.count,
                                totalRules: viewModel.ruleCategories.count,
                                questionCount: draftQuestionCount
                            )
                        )
                    }
                }

                Section {
                    ForEach(viewModel.ruleCategories) { rule in
                        let isSelected = draftSelection.contains(rule.ruleNumber)
                        let completed = viewModel.completedCount(for: rule)

                        Button {
                            toggle(rule.ruleNumber)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(rule.formattedTitle)
                                        .font(.body)
                                        .foregroundStyle(.primary)
                                        .multilineTextAlignment(.leading)

                                    Text(
                                        strings.ruleProgressSubtitle(
                                            completed: completed,
                                            total: rule.totalCount
                                        )
                                    )
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }

                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                            .padding(.vertical, 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle(strings.ruleSelectionTitle)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if !didInitialize {
                    draftSelection = viewModel.selectedRuleNumbers
                    didInitialize = true
                }
            }
        }
    }

    private func toggle(_ ruleNumber: String) {
        if draftSelection.contains(ruleNumber) {
            draftSelection.remove(ruleNumber)
        } else {
            draftSelection.insert(ruleNumber)
        }

        if !draftSelection.isEmpty {
            viewModel.updateSelectedRules(draftSelection)
        }
    }
}
