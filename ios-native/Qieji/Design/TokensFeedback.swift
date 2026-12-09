import SwiftUI

// 刪掉、搬走、分享記好的回饋（2.2 第 4 項）：數值照 .uiux/改版研究-2026-11-28 的 Paper-Feedback、Move 原型。
// Tokens.swift 的 Tok 本體滿 400 行，這一組放這裡。

extension Tok.Timing {
    /// 帶「復原」的提示條停這麼久，手指按在上面不算（真機再定：剛刪完按 ＋ 誤按到復原的話退回 toastStay）
    static let toastUndoStay: Double = 5
}

extension Tok.Shape {
    static let toastTile: CGFloat = 14 // 提示條左邊的小方磚（不放字）
    static let toastTileRadius: CGFloat = 3
    static let toastSepHeight: CGFloat = 20 // 字和「復原」中間那條 1 點細直線
    static let toastGap: CGFloat = 12 // 紙上：提示條右緣離 ＋ 多遠；目錄裡：底緣離頁點多遠
    static let moveNewGap: CGFloat = 6 // 搬行模式右上「＋ 新的一張」的 ＋ 跟字之間
}

extension Tok.Motion {
    static let moveBlockedDim: Double = 0.4 // 搬行模式：搬不進去的磚（就在這張、記事本）
    static let moveAwayWait: Double = 0.1 // 搬完目錄開始收、讓出紙面才開始滑
    static let moveAwaySeconds: Double = 0.3 // 搬走的那行往右下滑出（不變紅，跟左滑刪除分開）
}

extension Tok.Font {
    /// 提示條的「復原」、搬行模式的「新的一張」：callout 15 半粗
    static let calloutStrong = callout.weight(.semibold)
}
