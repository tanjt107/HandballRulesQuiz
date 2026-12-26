import SwiftUI

struct SettingsSheetView: View {
    @Bindable var viewModel: QuizViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showResetConfirmation = false

    var body: some View {
        if let strings = viewModel.strings {
            NavigationStack {
                Form {
                    Section(strings.languageSection) {
                        Picker(
                            strings.languageLabel,
                            selection: Binding(
                                get: { viewModel.language },
                                set: { viewModel.setLanguage($0) }
                            )
                        ) {
                            ForEach(AppLanguage.allCases) { lang in
                                Text(lang.displayName).tag(lang)
                            }
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()
                    }

                    Section(strings.questionPoolSection) {
                        NavigationLink {
                            RuleSelectionView(viewModel: viewModel)
                        } label: {
                            LabeledContent(
                                strings.selectedRulesLabel,
                                value: strings.selectedRulesSummary(
                                    selectedCount: viewModel.selectedRuleNumbers.count,
                                    totalRules: viewModel.ruleCategories.count,
                                    questionCount: viewModel.totalCount
                                )
                            )
                        }
                    }

                    Section(strings.sessionSection) {
                        LabeledContent(strings.completedLabel, value: "\(viewModel.completedCount)")
                        LabeledContent(strings.remainingLabel, value: "\(viewModel.remainingCount)")
                        LabeledContent(strings.totalLabel, value: "\(viewModel.totalCount)")

                        Button(role: .destructive) {
                            showResetConfirmation = true
                        } label: {
                            Text(strings.resetButton)
                        }
                    }

                    Section {
                        LabeledContent(strings.rulesVersionLabel, value: strings.rulesVersionValue)
                    } header: {
                        Text(strings.aboutSection)
                    } footer: {
                        Text(strings.disclaimerFooter)
                    }
                }
                .navigationTitle(strings.settingsTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(strings.done) {
                            dismiss()
                        }
                    }
                }
                .alert(strings.resetAlertTitle, isPresented: $showResetConfirmation) {
                    Button(strings.cancel, role: .cancel) {}
                    Button(strings.confirmReset, role: .destructive) {
                        viewModel.resetSession()
                        dismiss()
                    }
                } message: {
                    Text(strings.resetAlertMessage)
                }
            }
        }
    }
}
