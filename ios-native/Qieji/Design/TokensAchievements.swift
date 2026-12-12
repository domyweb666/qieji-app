import SwiftUI

// 成就（2.2 改版第 7 項，2026-12-13 改成貼紙版）：長相照豆鍵的貼紙版成就（成就原型.html、App/Achievements/AchievementStyle.swift），
// 豆鍵的深綠＋金換成茄記的深茄紫＋淡紫。貼紙是白邊剪影，要放在深底上才看得出來：設定頁的成就卡、成就頁每一組的底、詳情頁、拿到那一條都是深茄紫。
// Tokens.swift 的 Tok 本體滿 400 行，這一組放這裡。字級用系統字級樣式，跟著使用者的字級走。

extension Tok.Col {
    /// 深茄紫漸層上、下（深色模式再暗一點）
    static let achTop = Four(0x51285A, 0x3F1E47, 0x48204F, 0x36183D).color()
    static let achBottom = Four(0x2A1230, 0x200D25, 0x220E27, 0x18091C).color()
    static let achBackground = LinearGradient(colors: [achTop, achBottom], startPoint: .top, endPoint: .bottom)
    /// 深底上的奶油色字。次要、第三層用透明度分，增加對比時調高
    private static let achCreamFour = Four(0xFBF1E4, 0xFBF1E4, 0xFFFFFF, 0xFFFFFF)
    static let achCream = achCreamFour.color()
    static let achCreamSecondary = achCreamFour.color(0.72, high: (0.9, 0.9))
    static let achCreamTertiary = achCreamFour.color(0.56, high: (0.8, 0.8))
    /// 淡紫：日期膠囊、進度環、按鈕（豆鍵的金色）
    static let achGlow = Tok.solid(0xE7C3EA)
    static let achOnGlow = Tok.solid(0x2E1533)
    /// 深底上的小卡、分隔線
    static let achCard = Tok.solid(0xFFFFFF, 0.07)
    static let achSeparator = achCreamFour.color(0.13, high: (0.3, 0.3))
    /// 沒拿到的剪影、進度環的底
    static let achSilhouette = Tok.solid(0xFFFFFF)
    static let achRingTrack = Tok.solid(0xFFFFFF, 0.16)
    /// 拿到那一條
    static let achBanner = LinearGradient(
        colors: [Tok.solid(0x5E2F68), Tok.solid(0x3A1A41)],
        startPoint: .top,
        endPoint: .bottom
    )
    /// 貼紙、拿到那一條的影子
    static let achStickerShadow = Tok.solid(0x000000, 0.36)
    static let achBannerShadow = Tok.solid(0x000000, 0.28)
    /// 詳情頁貼紙後面那團光（拿到的亮、沒拿到的淡）
    static let achSpotOn = achCreamFour.color(0.16)
    static let achSpotOff = achCreamFour.color(0.05)
    /// 反光那條亮帶（從透明到最亮再退掉）
    static let achGlareClear = Tok.solid(0xFFFFFF, 0)
    static let achGlareBright = Tok.solid(0xFFFFFF, 0.5)
    static let achGlareSoft = Tok.solid(0xFFFFFF, 0.12)
    /// 設定入口的小紅點
    static let achDot = danger
}

extension Tok.Shape {
    static let achEntryCard: CGFloat = 128 // 設定頁成就卡那一排，一張小卡多寬（跟著字級放大）
    static let achEntrySticker: CGFloat = 88 // 那一排的小貼紙
    static let achGridSticker: CGFloat = 116 // 成就頁格子裡的貼紙
    static let achBannerSticker: CGFloat = 52 // 拿到那一條左邊的貼紙
    static let achBannerRadius: CGFloat = 32
    static let achBannerTilt: Double = -6 // 那一條的小貼紙斜放幾度
    static let achRing: CGFloat = 76 // 成就頁上面的進度環
    static let achRingLine: CGFloat = 7
    static let achScore: CGFloat = 52 // 成就頁上面「拿到幾張」的大數字
    static let achStickerShadowRatio: CGFloat = 0.035 // 貼紙影子的模糊＝邊長 × 這個比例
    static let achStickerShadowDrop: CGFloat = 0.04 // 影子往下多少＝邊長 × 這個比例
    static let achSilhouette: Double = 0.15 // 沒拿到的剪影多淡
    static let achSilhouetteSecret: Double = 0.1 // 秘密的剪影再淡一點
    static let achMarkRatio: CGFloat = 0.4 // 秘密剪影上的問號＝邊長 × 這個比例
    static let achMarkLift: CGFloat = 0.02 // 問號往下一點才在貼紙視覺中心
    static let achMarkFade: Double = 0.72
    static let achDot: CGFloat = 10 // 設定入口小紅點的直徑
    static let achDotEdge: CGFloat = 2 // 小紅點外面那圈底色
    static let achDotInset: CGFloat = 6 // 小紅點離按鈕右上角多遠
    // 詳情頁
    static let achStageMin: CGFloat = 160 // 放大貼紙那塊最矮多高
    static let achStageMax: CGFloat = 290 // 大貼紙最大多大
    static let achStageFill: CGFloat = 0.9 // 大貼紙佔那塊的幾成
    static let achStickerTurn: Double = -4 // 大貼紙平放時微微斜幾度
    static let achRestTiltX: Double = 6 // 沒人碰時往後仰幾度
    static let achRestTiltY: Double = -12 // 沒人碰時往左轉幾度
    static let achTiltLimit: Double = 34 // 拖著轉最多幾度
    static let achTiltGain: Double = 0.3 // 手指拖 1 點轉幾度
    static let achPerspective: CGFloat = 0.6
    static let achStickFromScale: CGFloat = 1.4 // 新拿到的貼紙從多大貼下來
    static let achStickFromTurn: Double = -16
    static let achStickFromLift: CGFloat = -36
    static let achSpotY: CGFloat = 0.58 // 後面那團光的中心在畫面幾成高
    static let achSpotRadius: CGFloat = 260
    static let achGlareLocked: Double = 0.35 // 沒拿到的剪影上，反光淡一點
    // 反光亮帶的位置（原型 .glare 的 background-position 換算，同豆鍵）：中心＝rest ＋ 轉的比例（−1～1）× sweep，轉到底就掃出貼紙外
    static let achGlareRest: CGFloat = 0.4925
    static let achGlareSweep: CGFloat = 0.9
    static let achGlareSpan: CGFloat = 1.36 // 亮帶起點、終點離中心多遠（斜的）
    static let achGlareTop: CGFloat = -0.13
    static let achGlareBottom: CGFloat = 1.13
    // 亮帶：透明 → 最亮 → 淡 → 透明
    static let achGlareFrom: CGFloat = 0.4
    static let achGlarePeak: CGFloat = 0.485
    static let achGlareFade: CGFloat = 0.51
    static let achGlareTo: CGFloat = 0.58
}

extension Tok.Font {
    static let achCardTitle = SwiftUI.Font.title3.weight(.semibold) // 設定頁成就卡「成就」
    static let achGroup = SwiftUI.Font.title3.weight(.semibold) // 成就頁每一組的標題
    static let achTag = SwiftUI.Font.caption.weight(.bold) // 「新」
    static let achPill = SwiftUI.Font.caption.weight(.semibold) // 日期膠囊

    /// 成就頁上面的大數字（大小跟著字級：外面用 @ScaledMetric 算好傳進來）
    static func achScore(_ size: CGFloat) -> SwiftUI.Font {
        .system(size: size, weight: .bold).monospacedDigit()
    }

    /// 秘密剪影上的問號
    static func achMark(_ side: CGFloat) -> SwiftUI.Font {
        .system(size: side * Tok.Shape.achMarkRatio, weight: .bold, design: .rounded)
    }
}

extension Tok.Motion {
    /// 拿到那一條滑下來、收起來（豆鍵 spring(duration: 0.38, bounce: 0.2)；iOS 16 沒有 bounce 寫法，換成 response／dampingFraction）
    static let achBanner = Animation.spring(response: 0.38, dampingFraction: 0.8)
    /// 大貼紙放開手彈回原本的角度（豆鍵 0.5 秒、bounce 0.3）
    static let achSettle = Animation.spring(response: 0.5, dampingFraction: 0.7)
    /// 新拿到的貼紙「啪」貼上來（豆鍵 0.62 秒、bounce 0.35）；等全螢幕蓋上來再開始
    static let achStick = Animation.spring(response: 0.62, dampingFraction: 0.65).delay(0.2)
}

extension Tok.Timing {
    static let achBannerStay: Double = 5 // 拿到那一條停多久自己收（又拿到新的就重新計時；點一下也收）
}
