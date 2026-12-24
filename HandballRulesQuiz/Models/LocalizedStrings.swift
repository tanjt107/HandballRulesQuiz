import Foundation

struct LocalizedStrings {
    let language: AppLanguage

    var appTitle: String { language == .zhHK ? "手球規則測驗" : "Handball Rules Quiz" }
    var settingsTitle: String { language == .zhHK ? "設定" : "Settings" }
    var done: String { language == .zhHK ? "完成" : "Done" }
    var languageSection: String { language == .zhHK ? "語言" : "Language" }
    var languageLabel: String { language == .zhHK ? "題庫語言" : "Quiz Language" }
    var questionPoolSection: String { language == .zhHK ? "題庫範圍" : "Question Pool" }
    var selectedRulesLabel: String { language == .zhHK ? "選擇規則" : "Selected Rules" }
    var ruleSelectionTitle: String { language == .zhHK ? "選擇規則" : "Select Rules" }
    var selectAll: String { language == .zhHK ? "全選" : "Select All" }
    var clearAll: String { language == .zhHK ? "全部清除" : "Clear All" }
    var selectAtLeastOneRuleHint: String {
        language == .zhHK
            ? "請最少選擇 1 條規則（否則會保留原有設定）。"
            : "Select at least 1 rule (otherwise your previous selection is kept)."
    }

    func selectedRulesSummary(selectedCount: Int, totalRules: Int, questionCount: Int) -> String {
        if selectedCount >= totalRules {
            return language == .zhHK ? "全部（\(totalRules)）" : "All (\(totalRules))"
        }
        return language == .zhHK
            ? "\(selectedCount) / \(totalRules)（\(questionCount) 題）"
            : "\(selectedCount) / \(totalRules) (\(questionCount) Qs)"
    }

    func ruleSelectionFooter(selectedCount: Int, totalRules: Int, questionCount: Int) -> String {
        language == .zhHK
            ? "已選 \(selectedCount) / \(totalRules) 條規則 · 共 \(questionCount) 題。切換規則不會清除已完成的題目進度。"
            : "\(selectedCount) of \(totalRules) rules selected · \(questionCount) questions. Changing rules preserves your completed progress."
    }

    func ruleProgressSubtitle(completed: Int, total: Int) -> String {
        language == .zhHK
            ? "已完成 \(completed) / \(total) 題"
            : "\(completed) / \(total) completed"
    }

    var sessionSection: String { language == .zhHK ? "練習進度" : "Session Progress" }
    var completedLabel: String { language == .zhHK ? "已完成題目" : "Completed" }
    var remainingLabel: String { language == .zhHK ? "剩餘題目" : "Remaining in Pool" }
    var totalLabel: String { language == .zhHK ? "總題數" : "Total Questions" }
    var resetButton: String { language == .zhHK ? "重設所有進度" : "Reset Session" }
    var resetAlertTitle: String { language == .zhHK ? "重設練習進度？" : "Reset Session?" }
    var resetAlertMessage: String {
        language == .zhHK
            ? "這會重設全部 432 題的練習進度，但會保留你已選擇的規則範圍。"
            : "This will reset progress for all 432 questions while keeping your current rule selection."
    }
    var cancel: String { language == .zhHK ? "取消" : "Cancel" }
    var confirmReset: String { language == .zhHK ? "重設" : "Reset" }

    var aboutSection: String { language == .zhHK ? "關於" : "About" }
    var rulesVersionLabel: String { language == .zhHK ? "規則版本" : "Rules Version" }
    var rulesVersionValue: String { language == .zhHK ? "IHF 2025年7月（離線版）" : "IHF July 2025 (Offline)" }
    var disclaimerFooter: String {
        language == .zhHK
            ? "本應用程式為獨立、非商業性質之手球規則學習工具，與國際手球聯會（IHF）及中國香港手球總會（HAHKC）並無任何關聯，亦未獲其認可或贊助。所有官方規則及相關內容之版權均歸各自版權持有人所有。正式賽事請一律以官方最新公布之規則為準。"
            : "This is an independent, non-commercial study tool and is not affiliated with, endorsed by, or sponsored by the International Handball Federation (IHF) or the Handball Association of Hong Kong, China (HAHKC). All official rules and content belong to their respective copyright holders. For official matches, always refer to the latest official rulebook."
    }

    var submit: String { language == .zhHK ? "提交答案" : "Submit" }
    var completeAndNext: String { language == .zhHK ? "完成並下一題" : "Complete & Next" }
    var keepInPool: String { language == .zhHK ? "保留於題庫" : "Keep in Pool" }
    var nextQuestion: String { language == .zhHK ? "下一題" : "Next Question" }

    var correctHeadline: String { language == .zhHK ? "答對了！" : "Correct!" }
    var incorrectHeadline: String { language == .zhHK ? "答錯了" : "Incorrect" }
    var correctAnswersPrefix: String { language == .zhHK ? "正確答案：" : "Correct answer(s): " }
    var ruleReferencesTitle: String { language == .zhHK ? "規則出處" : "Rule References" }
    var tapRuleToReadHint: String { language == .zhHK ? "點擊查閱條文" : "Tap to read rule" }
    var ruleNotFoundTitle: String { language == .zhHK ? "找不到相關條文" : "Rule Not Found" }

    var badgeMissed: String { language == .zhHK ? "漏選" : "Missed" }
    var badgeWrong: String { language == .zhHK ? "錯選" : "Wrong" }
    var badgeCorrect: String { language == .zhHK ? "正確" : "Correct" }

    var allDoneTitle: String { language == .zhHK ? "全部題目已完成！" : "All Questions Completed!" }
    func allDoneSubtitle(total: Int) -> String {
        language == .zhHK
            ? "你已完成全部 \(total) 道手球規則題目。隨時可重設題庫再作訓練。"
            : "You've completed all \(total) handball rules questions. Reset anytime for another full run."
    }
    var startOver: String { language == .zhHK ? "重新開始" : "Start Over" }

    func progressSummary(completed: Int, total: Int, remaining: Int) -> String {
        language == .zhHK
            ? "已完成 \(completed) / \(total) · 剩餘 \(remaining) 題"
            : "\(completed) / \(total) Completed · \(remaining) Left"
    }

    var loadErrorTitle: String { language == .zhHK ? "無法載入題庫" : "Failed to Load Question Bank" }
}
