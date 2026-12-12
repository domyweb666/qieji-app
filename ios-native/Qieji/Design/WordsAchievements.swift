import Foundation

/// 成就頁與解鎖提示的字（2.2 改版第 7 項，照蔬菜家族共用的成就頁）。成就本身的名字在 Core/Achievements.swift
extension Words {
    static let achievements = "成就"
    static let achUnlockedLead = "已解鎖"
    static let achUnlocked = "解鎖成就"
    static let achSecretTitle = "？？？"
    static let achSecretDetail = "做著做著就知道了"
    static let achFoot = "只數做了的，不數連續。拿到了就不會收回去。"
    static let achBannerHint = "點兩下收起來"
    static let achSecretVoice = "還沒解鎖的驚喜成就"

    static func achProgressVoice(_ count: Int, _ total: Int) -> String {
        "已解鎖 \(count) 個，共 \(total) 個"
    }

    static func achCellVoice(_ title: String, _ detail: String, on: Bool) -> String {
        on ? "已解鎖：\(title)，\(detail)" : "還沒解鎖：\(title)，\(detail)"
    }

    static func achBannerVoice(_ title: String) -> String {
        "解鎖成就：\(title)"
    }
}
