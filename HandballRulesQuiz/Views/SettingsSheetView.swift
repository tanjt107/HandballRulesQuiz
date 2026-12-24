import SwiftUI

struct SettingsSheetView: View {
    @Bindable var viewModel: QuizViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showResetConfirmation = false

    var body: some View {
        NavigationStack {
            Form {
                Section(viewModel.strings.languageSection) {
                    Picker(
                        viewModel.strings.languageLabel,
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

                Section(viewModel.strings.questionPoolSection) {
                    NavigationLink {
                        RuleSelectionView(viewModel: viewModel)
                    } label: {
                        LabeledContent(
                            viewModel.strings.selectedRulesLabel,
                            value: viewModel.strings.selectedRulesSummary(
                                selectedCount: viewModel.selectedRuleNumbers.count,
                                totalRules: viewModel.ruleCategories.count,
                                questionCount: viewModel.totalCount
                            )
                        )
                    }
                }

                Section(viewModel.strings.sessionSection) {
                    LabeledContent(viewModel.strings.completedLabel, value: "\(viewModel.completedCount)")
                    LabeledContent(viewModel.strings.remainingLabel, value: "\(viewModel.remainingCount)")
                    LabeledContent(viewModel.strings.totalLabel, value: "\(viewModel.totalCount)")

                    Button(role: .destructive) {
                        showResetConfirmation = true
                    } label: {
                        Text(viewModel.strings.resetButton)
                    }
                }

                Section {
                    LabeledContent(viewModel.strings.rulesVersionLabel, value: viewModel.strings.rulesVersionValue)
                } header: {
                    Text(viewModel.strings.aboutSection)
                } footer: {
                    Text(viewModel.strings.disclaimerFooter)
                }
            }
            .navigationTitle(viewModel.strings.settingsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(viewModel.strings.done) {
                        dismiss()
                    }
                }
            }
            .alert(viewModel.strings.resetAlertTitle, isPresented: $showResetConfirmation) {
                Button(viewModel.strings.cancel, role: .cancel) {}
                Button(viewModel.strings.confirmReset, role: .destructive) {
                    viewModel.resetSession()
                    dismiss()
                }
            } message: {
                Text(viewModel.strings.resetAlertMessage)
            }
        }
    }
}
