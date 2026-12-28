import SwiftUI

@main
struct HandballRulesQuizApp: App {
    @State private var viewModel = QuizViewModel()

    var body: some Scene {
        WindowGroup {
            QuizView(viewModel: viewModel)
                .task {
                    await viewModel.syncFromPlatform()
                }
        }
    }
}
