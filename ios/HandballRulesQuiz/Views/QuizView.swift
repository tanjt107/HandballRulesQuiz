import SwiftUI

struct QuizView: View {
    @Bindable var viewModel: QuizViewModel
    @State private var showSettings = false
    @State private var showResetConfirmation = false
    @State private var selectedRuleRef: ResolvedRuleReference?
    @State private var selectionPulse = 0

    var body: some View {
        let strings = viewModel.strings

        NavigationStack {
            Group {
                if let error = viewModel.loadErrorMessage {
                    errorStateView(message: error)
                } else if let strings {
                    if viewModel.isCompleted {
                        completedStateView(strings: strings)
                    } else if let question = viewModel.currentQuestion {
                        activeQuizView(for: question, strings: strings)
                    } else {
                        ProgressView()
                    }
                } else {
                    ProgressView()
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(strings?.appTitle ?? "Handball Rules Quiz")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel(strings?.settingsTitle ?? "Settings")
                    .disabled(strings == nil)
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsSheetView(viewModel: viewModel)
            }
            .sheet(item: $selectedRuleRef) { ref in
                if let strings {
                    RulebookSheetView(
                        reference: ref,
                        entries: viewModel.rulebookEntries(for: ref),
                        edition: viewModel.rulebookEdition,
                        strings: strings
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func activeQuizView(for question: QuizQuestion, strings: LocalizedStrings) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Color.clear
                        .frame(height: 0)
                        .id("top")

                    progressHeader(strings: strings)

                    questionCard(for: question)

                    VStack(spacing: 10) {
                        ForEach(question.answers) { option in
                            OptionRowView(
                                option: option,
                                state: optionState(for: option),
                                strings: strings,
                                isLocked: viewModel.submissionResult != nil
                            ) {
                                selectionPulse += 1
                                viewModel.toggleOption(option.answerNumber)
                            }
                        }
                    }

                    if let result = viewModel.submissionResult {
                        feedbackCard(for: question, result: result, strings: strings)
                            .id("feedback")
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .sensoryFeedback(.selection, trigger: selectionPulse)
            .onChange(of: viewModel.currentQuestionID) { _, _ in
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("top", anchor: .top)
                }
            }
            .onChange(of: viewModel.submissionResult) { _, newValue in
                if newValue != nil {
                    withAnimation(.easeOut(duration: 0.25)) {
                        proxy.scrollTo("feedback", anchor: .bottom)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomActionBar(strings: strings)
            }
        }
    }

    private func progressHeader(strings: LocalizedStrings) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(
                    strings.progressSummary(
                        completed: viewModel.completedCount,
                        total: viewModel.totalCount,
                        remaining: viewModel.remainingCount
                    )
                )
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                Spacer()
            }

            ProgressView(value: viewModel.progressFraction)
                .tint(.accentColor)
        }
    }

    private func questionCard(for question: QuizQuestion) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(question.id)
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.accentColor, in: Capsule())

                Text(question.formattedRuleHeader)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Text(question.phrase)
                .font(.body)
                .foregroundStyle(.primary)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .quizCardStyle()
    }

    private func feedbackCard(for question: QuizQuestion, result: SubmissionResult, strings: LocalizedStrings) -> some View {
        let isCorrect = result.isFullyCorrect
        let correctLetters = question.answers
            .filter(\.isCorrect)
            .map(\.answerNumber)
            .joined(separator: ", ")
        let resolvedRefs = question.ruleReferences

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(isCorrect ? .green : .red)

                Text(isCorrect ? strings.correctHeadline : strings.incorrectHeadline)
                    .font(.headline)
                    .foregroundStyle(isCorrect ? .green : .red)
            }

            Text("\(strings.correctAnswersPrefix)\(correctLetters)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            if !resolvedRefs.isEmpty {
                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(strings.ruleReferencesTitle)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        Spacer()

                        Text(strings.tapRuleToReadHint)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }

                    ReferenceChipFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                        ForEach(resolvedRefs) { ref in
                            Button {
                                selectedRuleRef = ref
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "book.closed")
                                        .font(.caption2)
                                    Text(ref.displayLabel)
                                        .font(.caption.weight(.medium))
                                }
                                .foregroundStyle(Color.accentColor)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    Color.accentColor.opacity(0.12),
                                    in: Capsule()
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .quizCardStyle()
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder((isCorrect ? Color.green : Color.red).opacity(0.45), lineWidth: 1.5)
        )
    }

    private func bottomActionBar(strings: LocalizedStrings) -> some View {
        VStack(spacing: 10) {
            if let result = viewModel.submissionResult {
                if result.isFullyCorrect {
                    Button {
                        viewModel.completeCurrentAndAdvance()
                    } label: {
                        Label(strings.completeAndNext, systemImage: "checkmark.circle")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    Button {
                        viewModel.keepCurrentAndAdvance()
                    } label: {
                        Text(strings.keepInPool)
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                } else {
                    Button {
                        viewModel.keepCurrentAndAdvance()
                    } label: {
                        Text(strings.nextQuestion)
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            } else {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        viewModel.submitAnswer()
                    }
                } label: {
                    Text(strings.submit)
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!viewModel.canSubmit)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 12)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Divider()
        }
    }

    private func completedStateView(strings: LocalizedStrings) -> some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)

            Text(strings.allDoneTitle)
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            Text(strings.allDoneSubtitle(total: viewModel.totalCount))
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Button {
                showResetConfirmation = true
            } label: {
                Text(strings.startOver)
                    .font(.headline)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.top, 8)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .alert(strings.resetAlertTitle, isPresented: $showResetConfirmation) {
            Button(strings.cancel, role: .cancel) {}
            Button(strings.confirmReset, role: .destructive) {
                viewModel.resetSession()
            }
        } message: {
            Text(strings.resetAlertMessage)
        }
    }

    private func errorStateView(message: String) -> some View {
        ContentUnavailableView(
            viewModel.loadErrorTitle,
            systemImage: "exclamationmark.triangle",
            description: Text(message)
        )
    }

    private func optionState(for option: AnswerOption) -> OptionFeedbackState {
        if let result = viewModel.submissionResult {
            return result.state(for: option)
        }
        return viewModel.selectedAnswerIDs.contains(option.answerNumber) ? .selected : .neutral
    }
}

extension View {
    func quizCardStyle() -> some View {
        self
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color(.secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
    }
}
