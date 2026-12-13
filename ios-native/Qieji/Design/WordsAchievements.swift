import Foundation

/// 成就的字（2.2 改版第 7 項；2026-12-13 改成貼紙版，照豆鍵 AchievementText 的說法：「張」、「貼紙」）。
/// 成就本身的名字與條件在 Core/Achievements.swift
extension Words {
    static let achievements = "成就"
    static let achSeeAll = "所有成就"
    static let achSecretTitle = "？？？"
    static let achSecretDetail = "做著做著就知道了"
    static let achFoot = "只數做了的，不數連續。拿到了就不會收回去。"
    static let achNotYet = "還沒拿到"
    static let achNewTag = "新"
    static let achClose = "關閉"
    static let achHintGot = "拖著轉轉看，光會跟著走"
    static let achHintLocked = "還沒拿到，也可以拿起來轉"
    static let achStripEmpty = "拿到的貼紙會貼在這裡"
    static let achBannerOneHint = "點一下拿起來看"
    static let achBannerManyHint = "點一下去看"
    static let achDotVoice = "有新的貼紙"

    /// 「3／16 張」
    static func achScore(_ got: Int, _ total: Int) -> String {
        "\(got)／\(total) 張"
    }

    /// 成就頁大數字旁邊那段：「／16 張」
    static func achScoreTail(_ total: Int) -> String {
        "／\(total) 張"
    }

    /// 每一組右邊：「2／6」
    static func achGroupCount(_ got: Int, _ total: Int) -> String {
        "\(got)／\(total)"
    }

    static func achProgressVoice(_ got: Int, _ total: Int) -> String {
        "拿到 \(got) 張，共 \(total) 張"
    }

    /// 秘密的沒拿到時不說名字
    static func achShownTitle(_ item: Achievement, got: Bool) -> String {
        item.hidden && !got ? achSecretTitle : item.title
    }

    static func achShownDetail(_ item: Achievement, got: Bool) -> String {
        item.hidden && !got ? achSecretDetail : item.detail
    }

    /// 拿到那一條的大字：一張寫名字，好幾張寫張數
    static func achBannerTitle(_ items: [Achievement]) -> String {
        if items.count == 1, let one = items.first {
            return "拿到新貼紙：\(one.title)"
        }
        return "拿到 \(items.count) 張新貼紙"
    }

    /// 「2026/12/13」：詳情頁的日期膠囊
    static func achDay(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d/%02d/%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// 「2026/12/13 拿到」
    static func achGotOn(_ date: Date) -> String {
        "\(achDay(date)) 拿到"
    }

    /// 「12/13 拿到」：設定頁那一排的小卡
    static func achGotOnShort(_ date: Date) -> String {
        "\(achDay(date).dropFirst(5)) 拿到"
    }

    /// 語音朗讀：「長長一張，已拿到，2026年12月13日」「十行，還沒拿到，累積記下 10 行」「秘密貼紙，還沒拿到」
    static func achSpoken(_ item: Achievement, date: Date?) -> String {
        if let date {
            return "\(item.title)，已拿到，\(date.formatted(date: .long, time: .omitted))"
        }
        if item.hidden {
            return "秘密貼紙，還沒拿到"
        }
        return "\(item.title)，還沒拿到，\(item.detail)"
    }
}
