import SwiftUI
import UIKit

// 四種模式（淺、深、增加對比淺、增加對比深）與對比計算（2026-12-09 多米定案第 8 項：深色與增加對比）。
// Tokens.swift 快滿 500 行，Four 從那裡搬過來，跟算對比的放一起。分享擴充、小工具也編這一份（project.yml）。

/// 四種模式各一個色碼（0xRRGGBB）
struct Four {
    let light: UInt32
    let dark: UInt32
    let hcLight: UInt32
    let hcDark: UInt32

    init(_ light: UInt32, _ dark: UInt32, _ hcLight: UInt32, _ hcDark: UInt32) {
        self.light = light
        self.dark = dark
        self.hcLight = hcLight
        self.hcDark = hcDark
    }

    /// 這個外觀用哪一個色碼：系統「增加對比」打開時用 hc 那組
    func hex(_ trait: UITraitCollection) -> UInt32 {
        let high = trait.accessibilityContrast == .high
        if trait.userInterfaceStyle == .dark {
            return high ? hcDark : dark
        }
        return high ? hcLight : light
    }

    /// 跟著系統深淺色、增加對比換的顏色；alpha＝淺色、深色各自的透明度。
    /// high＝增加對比時的透明度（淺、深），沒給就跟平常一樣。換外觀時系統自己重畫，不用另外通知
    func color(_ alphaLight: Double = 1, _ alphaDark: Double? = nil, high: (Double, Double)? = nil) -> Color {
        let four = self, usual = (alphaLight, alphaDark ?? alphaLight)
        return Color(UIColor { trait in
            var alpha = usual
            if trait.accessibilityContrast == .high, let high {
                alpha = high
            }
            return Tok.uiColor(four.hex(trait), trait.userInterfaceStyle == .dark ? alpha.1 : alpha.0)
        })
    }
}

/// WCAG 2.x 的相對亮度與對比（深色磚、磚上字色、測試都用這一份）
enum Contrast {
    /// 磚上的字只有這兩種顏色：白、深梅
    static let lightInk: UInt32 = 0xFFFFFF
    static let darkInk: UInt32 = 0x2B2230
    /// 小方磚（22、26、32 點）上的字要到這麼多，不夠就沿用淺色那個磚色
    static let smallText: Double = 4.5

    static func luminance(_ hex: UInt32) -> Double {
        func channel(_ shift: UInt32) -> Double {
            let value = Double((hex >> shift) & 0xFF) / 255
            return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
    }

    /// 兩個不透明色的對比（1～21）
    static func ratio(_ first: UInt32, _ second: UInt32) -> Double {
        let one = luminance(first), two = luminance(second)
        return (max(one, two) + 0.05) / (min(one, two) + 0.05)
    }

    /// 半透明的 top 疊在 base 上看起來是什麼色（各色板直接照比例混）
    static func over(_ top: UInt32, _ alpha: Double, _ base: UInt32) -> UInt32 {
        func channel(_ shift: UInt32) -> UInt32 {
            let up = Double((top >> shift) & 0xFF), down = Double((base >> shift) & 0xFF)
            return UInt32((down + (up - down) * alpha).rounded()) << shift
        }
        return channel(16) | channel(8) | channel(0)
    }

    /// 磚上的字：白字、深字哪個對比高用哪個（淺色九個磚色算出來跟以前一樣：只有黑豆是白字）
    static func ink(_ tile: UInt32) -> UInt32 {
        ratio(lightInk, tile) >= ratio(darkInk, tile) ? lightInk : darkInk
    }
}

extension Tok.Col {
    /// 行右邊把手六點。平常照舊（2.1 的次要灰 × 0.55，L24 鎖定，不跟著次要字變深）；
    /// 增加對比時換去染色的灰，對九張紙至少 3:1（淺色 3.27、深色 3.47）
    static let grip = Four(0x75677A, 0xB5A6BB, 0x444444, 0xE0E0E0)
        .color(Tok.Shape.gripDotOpacity, high: (0.65, Tok.Shape.gripDotOpacity))
    /// 輸入框的卡：淺色照舊不透明奶油白（L19）；深色 A 案中性梅灰，比變暗的紙亮（12/09 多米選 A）
    static let composerCard = Four(0xFFFCF6, 0x564A5C, 0xFFFCF6, 0x564A5C).color()
    /// 輸入框卡外緣 1 點髮絲：只有深色畫（白 12%，跟資料夾框的亮線深色同一個值）
    static let composerEdge = Four(0xFFFFFF, 0xFFFFFF, 0xFFFFFF, 0xFFFFFF).color(0, 0.12)
}
