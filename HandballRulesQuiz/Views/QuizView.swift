import SwiftUI

struct QuizView: View {
    @Bindable var viewModel: QuizViewModel
    @State private var showSettings = false
    @State private var showResetConfirmation = false
    @State private var selectedRuleRef: ResolvedRuleReference?
    @State private var selectionPulse = 0

    var body: some View {
        NavigationStack {
            Group {
                if let error = viewModel.loadErrorMessage {
                    errorStateView(message: error)
                } else if viewModel.isCompleted {
                    completedStateView
                } else if let question = viewModel.currentQuestion {
                    activeQuizView(for: question)
                } else {
                    ProgressView()
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(viewModel.strings.appTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel(viewModel.strings.settingsTitle)
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsSheetView(viewModel: viewModel)
            }
            .sheet(item: $selectedRuleRef) { ref in
                RulebookSheetView(
                    reference: ref,
                    entries: viewModel.rulebookEntries(for: ref),
                    edition: viewModel.rulebookEdition,
                    strings: viewModel.strings
                )
            }
        }
    }

    @ViewBuilder
    private func activeQuizView(for question: QuizQuestion) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Color.clear
                        .frame(height: 0)
                        .id("top")

                    progressHeader

                    questionCard(for: question)

                    VStack(spacing: 10) {
                        ForEach(question.answers) { option in
                            OptionRowView(
                                option: option,
                                state: optionState(for: option),
                                strings: viewModel.strings,
                                isLocked: viewModel.submissionResult != nil
                            ) {
                                selectionPulse += 1
                                viewModel.toggleOption(option.answerNumber)
                            }
                        }
                    }

                    if let result = viewModel.submissionResult {
                        feedbackCard(for: question, result: result)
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
                bottomActionBar
            }
        }
    }

    private var progressHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(
                    viewModel.strings.progressSummary(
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

                Text(question.formattedRuleHeader(for: viewModel.language))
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

    private func feedbackCard(for question: QuizQuestion, result: SubmissionResult) -> some View {
        let isCorrect = result.isFullyCorrect
        let correctLetters = question.answers
            .filter(\.isCorrect)
            .map(\.answerNumber)
            .joined(separator: ", ")
        let resolvedRefs = viewModel.resolvedRuleReferences(for: question)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(isCorrect ? .green : .red)

                Text(isCorrect ? viewModel.strings.correctHeadline : viewModel.strings.incorrectHeadline)
                    .font(.headline)
                    .foregroundStyle(isCorrect ? .green : .red)
            }

            Text("\(viewModel.strings.correctAnswersPrefix)\(correctLetters)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            if !resolvedRefs.isEmpty {
                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(viewModel.strings.ruleReferencesTitle)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        Spacer()

                        Text(viewModel.strings.tapRuleToReadHint)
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

    private var bottomActionBar: some View {
        VStack(spacing: 10) {
            if let result = viewModel.submissionResult {
                if result.isFullyCorrect {
                    Button {
                        viewModel.completeCurrentAndAdvance()
                    } label: {
                        Label(viewModel.strings.completeAndNext, systemImage: "checkmark.circle")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    Button {
                        viewModel.keepCurrentAndAdvance()
                    } label: {
                        Text(viewModel.strings.keepInPool)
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
                        Text(viewModel.strings.nextQuestion)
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
                    Text(viewModel.strings.submit)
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

    private var completedStateView: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)

            Text(viewModel.strings.allDoneTitle)
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            Text(viewModel.strings.allDoneSubtitle(total: viewModel.totalCount))
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Button {
                showResetConfirmation = true
            } label: {
                Text(viewModel.strings.startOver)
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
        .alert(viewModel.strings.resetAlertTitle, isPresented: $showResetConfirmation) {
            Button(viewModel.strings.cancel, role: .cancel) {}
            Button(viewModel.strings.confirmReset, role: .destructive) {
                viewModel.resetSession()
            }
        } message: {
            Text(viewModel.strings.resetAlertMessage)
        }
    }

    private func errorStateView(message: String) -> some View {
        ContentUnavailableView(
            viewModel.strings.loadErrorTitle,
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
