import SwiftUI

// 成就頁與解鎖提示（2.2 改版第 7 項）：數值照蔬菜家族共用的成就元件（薯記 VeggieAchievements），換成茄記的代號。
// Tokens.swift 的 Tok 本體滿 400 行，這一組放這裡。字級用系統字級樣式，跟著使用者的字級走。

extension Tok.Shape {
    static let achBadge: CGFloat = 56 // 成就頁一枚徽章
    static let achBannerBadge: CGFloat = 36 // 解鎖提示左邊那枚
    static let achCellMin: CGFloat = 96 // 一格最窄多寬（放不下就少一欄）
    static let achBar: CGFloat = 8 // 「已解鎖」下面的進度條
    static let achRingOn: CGFloat = 2 // 解鎖的徽章外圈
    static let achLockPad: CGFloat = 3 // 沒解鎖那把小鎖外面的圓底
    static let achFillOn: Double = 0.16 // 解鎖的徽章底色（茄紫多淡）
    static let achFillOff: Double = 0.1
    static let achRingOff: Double = 0.4
    static let achBannerEdge: Double = 0.35 // 提示外框的茄紫多淡
}

extension Tok.Font {
    static let achIcon = SwiftUI.Font.title2.weight(.semibold) // 成就頁徽章裡的圖示
    static let achBannerIcon = SwiftUI.Font.callout.weight(.semibold) // 提示那枚小徽章裡的圖示
    static let achLock = SwiftUI.Font.caption2.weight(.bold)
}

extension Tok.Motion {
    /// 解鎖提示從上面滑下來、收回去（不過頭）
    static let achBanner = Animation.spring(response: 0.35, dampingFraction: 1)
}

extension Tok.Timing {
    static let achBannerStay: Double = 3 // 解鎖提示停多久自己收（點一下也收）
}
