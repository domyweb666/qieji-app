@testable import Qieji
import SwiftUI
import UIKit
import XCTest

/// 深色與增加對比（2026-12-09 第 8 項）：次要字新值、增加對比開／關取到的值、每張紙時間列的對比、深色磚、深色輸入卡
final class ContrastTests: XCTestCase {
    /// 淺／深 × 平常／增加對比
    private func look(dark: Bool, high: Bool) -> UITraitCollection {
        UITraitCollection(traitsFrom: [
            UITraitCollection(userInterfaceStyle: dark ? .dark : .light),
            UITraitCollection(accessibilityContrast: high ? .high : .normal),
        ])
    }

    /// 在這個外觀下實際畫出來的色碼和透明度
    private func seen(_ color: Color, _ trait: UITraitCollection) -> (hex: UInt32, alpha: Double) {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        XCTAssertTrue(UIColor(color).resolvedColor(with: trait).getRed(&red, green: &green, blue: &blue, alpha: &alpha))
        func byte(_ value: CGFloat) -> UInt32 {
            UInt32((value * 255).rounded())
        }
        return (byte(red) << 16 | byte(green) << 8 | byte(blue), Double(alpha))
    }

    private func hex(_ color: Color, _ trait: UITraitCollection) -> UInt32 {
        seen(color, trait).hex
    }

    /// 半透明的字疊在紙上看起來的對比
    private func ratio(_ color: Color, on paper: Color, _ trait: UITraitCollection) -> Double {
        let top = seen(color, trait), base = hex(paper, trait)
        return Contrast.ratio(Contrast.over(top.hex, top.alpha, base), base)
    }

    // MARK: 對比公式

    func testRatioFollowsWcag() {
        XCTAssertEqual(Contrast.ratio(0xFFFFFF, 0x000000), 21, accuracy: 0.001)
        XCTAssertEqual(Contrast.ratio(0x777777, 0x777777), 1, accuracy: 0.001)
        // 規格算過的：舊次要字在深色白蘿蔔 3.96、新的 4.72
        XCTAssertEqual(Contrast.ratio(0xB5A6BB, 0x4E464D), 3.96, accuracy: 0.01)
        XCTAssertEqual(Contrast.ratio(0xC4B6C9, 0x4E464D), 4.72, accuracy: 0.01)
        XCTAssertEqual(Contrast.over(0x000000, 0.5, 0xFFFFFF), 0x808080)
    }

    // MARK: 次要字

    func testTextSecondaryIsOneStepDarker() {
        XCTAssertEqual(hex(Tok.Col.textSecondary, look(dark: false, high: false)), 0x6E6073)
        XCTAssertEqual(hex(Tok.Col.textSecondary, look(dark: true, high: false)), 0xC4B6C9)
    }

    /// 時間列（次要字）在九張紙上：平常至少 4.5:1，增加對比至少 7:1
    func testTimeRowReadsOnEveryPaper() {
        for dark in [false, true] {
            for high in [false, true] {
                let trait = look(dark: dark, high: high)
                for key in NoteColor.keys {
                    let got = ratio(Tok.Col.textSecondary, on: Tok.note(key).paper, trait)
                    XCTAssertGreaterThanOrEqual(got, high ? 7 : 4.5, "\(key) 深色 \(dark) 增加對比 \(high)")
                }
            }
        }
    }

    // MARK: 增加對比開、關

    /// 沒開增加對比：劃掉的字（L23）、把手（L24）跟 2.1 一模一樣
    func testUsualModeKeepsLockedLooks() {
        let light = look(dark: false, high: false), dark = look(dark: true, high: false)
        XCTAssertEqual(seen(Tok.Col.textStrike, light).hex, 0x2E2233)
        XCTAssertEqual(seen(Tok.Col.textStrike, light).alpha, 0.38, accuracy: 0.001)
        XCTAssertEqual(seen(Tok.Col.textStrike, dark).hex, 0xF2EAF1)
        XCTAssertEqual(seen(Tok.Col.textStrike, dark).alpha, 0.45, accuracy: 0.001)
        XCTAssertEqual(seen(Tok.Col.grip, light).hex, 0x75677A)
        XCTAssertEqual(seen(Tok.Col.grip, light).alpha, 0.55, accuracy: 0.001)
        XCTAssertEqual(seen(Tok.Col.grip, dark).hex, 0xB5A6BB)
        XCTAssertEqual(seen(Tok.Col.grip, dark).alpha, 0.55, accuracy: 0.001)
        XCTAssertEqual(hex(Tok.Col.textPrimary, light), 0x2E2233)
        XCTAssertEqual(hex(Tok.Col.accent, light), 0x7D467F)
        XCTAssertEqual(hex(Tok.Col.accent, dark), 0xCDA3D0)
        XCTAssertEqual(seen(Tok.Col.menuSep, light).alpha, 0.12, accuracy: 0.001)
    }

    /// 開了增加對比：文字去染色、紙底與茄紫用 hc 值、劃掉的字 0.55、線的透明度加倍
    func testHighContrastSwapsInItsOwnSet() {
        let light = look(dark: false, high: true), dark = look(dark: true, high: true)
        XCTAssertEqual(hex(Tok.Col.textPrimary, light), 0x161616)
        XCTAssertEqual(hex(Tok.Col.textPrimary, dark), 0xFFFFFF)
        XCTAssertEqual(hex(Tok.Col.textSecondary, light), 0x444444)
        XCTAssertEqual(hex(Tok.Col.textSecondary, dark), 0xE0E0E0)
        XCTAssertEqual(hex(Tok.Col.accent, light), 0x5E2E60)
        XCTAssertEqual(hex(Tok.Col.accent, dark), 0xE3BFE6)
        XCTAssertEqual(hex(Tok.note("yellow").paper, dark), 0x473B30)
        XCTAssertEqual(hex(Tok.note("purple").paper, dark), 0x392D3F)
        XCTAssertEqual(seen(Tok.Col.textStrike, light).alpha, 0.55, accuracy: 0.001)
        XCTAssertEqual(seen(Tok.Col.textStrike, dark).alpha, 0.55, accuracy: 0.001)
        XCTAssertEqual(seen(Tok.Col.menuSep, light).alpha, 0.24, accuracy: 0.001)
        XCTAssertEqual(seen(Tok.Col.menuSep, dark).alpha, 0.36, accuracy: 0.001)
    }

    /// 增加對比：把手六點在九張紙上至少 3:1；格線比平常更看得出來
    func testHighContrastGripAndRules() {
        for dark in [false, true] {
            let usual = look(dark: dark, high: false), high = look(dark: dark, high: true)
            for key in NoteColor.keys {
                let colors = Tok.note(key)
                XCTAssertGreaterThanOrEqual(ratio(Tok.Col.grip, on: colors.paper, high), 3, "\(key) 深色 \(dark)")
                let before = Contrast.ratio(hex(colors.rule, usual), hex(colors.paper, usual))
                let after = Contrast.ratio(hex(colors.rule, high), hex(colors.paper, high))
                XCTAssertGreaterThan(after, before, "\(key) 深色 \(dark)")
            }
        }
    }

    // MARK: 磚

    /// 淺色磚色、磚上字色跟以前一樣（只有黑豆白字）
    func testLightTilesUnchanged() {
        let light = look(dark: false, high: false)
        let before: [String: UInt32] = [
            "purple": 0xA985AE, "yellow": 0xE8C468, "orange": 0xE8945C, "red": 0xD97C6C, "blue": 0x8E9BC6,
            "green": 0x9DAF6A, "gray": 0xBFA88E, "black": 0x4E3F4C, "white": 0xEDE3D2,
        ]
        for key in NoteColor.keys {
            let colors = Tok.note(key)
            XCTAssertEqual(hex(colors.dot, light), before[key], key)
            XCTAssertEqual(hex(colors.small, light), before[key], key)
            XCTAssertEqual(hex(colors.ink, light), key == "black" ? 0xFFFFFF : 0x2B2230, key)
        }
    }

    /// 深色磚：對目錄面板 2.5–6:1、64 點磚上的字至少 3:1；22、32 點小方磚的字至少 4.5:1
    func testDarkTilesSitInTheirRange() {
        let dark = look(dark: true, high: false)
        let panel = hex(Tok.Col.surface, dark)
        for key in NoteColor.keys {
            let colors = Tok.note(key), tile = hex(colors.dot, dark), small = hex(colors.small, dark)
            let onPanel = Contrast.ratio(tile, panel)
            XCTAssertTrue((2.5 ... 6).contains(onPanel), "\(key) 磚對面板 \(onPanel)")
            XCTAssertGreaterThanOrEqual(Contrast.ratio(hex(colors.ink, dark), tile), 3, key)
            XCTAssertGreaterThanOrEqual(Contrast.ratio(hex(colors.smallInk, dark), small), Contrast.smallText, key)
        }
        XCTAssertEqual(hex(Tok.note("black").dot, dark), 0x6E5E6C)
    }

    /// 字不夠 4.5:1 的小方磚沿用淺色磚色（紅、藍）；其他跟大磚同一個深色值
    func testSmallTilesFallBackOnlyWhenNeeded() {
        let dark = look(dark: true, high: false)
        XCTAssertEqual(hex(Tok.note("red").small, dark), 0xD97C6C)
        XCTAssertEqual(hex(Tok.note("blue").small, dark), 0x8E9BC6)
        XCTAssertEqual(hex(Tok.note("purple").small, dark), hex(Tok.note("purple").dot, dark))
    }

    /// 淺色白蘿蔔磚的框用磚色深一階，在奶油面板上看得出邊；其他磚的框還是格線
    func testWhiteTileEdge() {
        let light = look(dark: false, high: false)
        let white = Tok.note("white")
        XCTAssertEqual(hex(white.edge, light), 0xD6CCBF)
        XCTAssertGreaterThan(
            Contrast.ratio(hex(white.edge, light), hex(Tok.Col.surface, light)),
            Contrast.ratio(hex(white.rule, light), hex(Tok.Col.surface, light))
        )
        XCTAssertEqual(hex(Tok.note("yellow").edge, light), hex(Tok.note("yellow").rule, light))
    }

    // MARK: 輸入框

    /// 淺色卡面照舊；深色 A 案：中性梅灰、白 12% 髮絲，主字在卡上至少 7:1
    func testComposerCard() {
        let light = look(dark: false, high: false), dark = look(dark: true, high: false)
        XCTAssertEqual(hex(Tok.Col.composerCard, light), hex(Tok.Col.surface, light))
        XCTAssertEqual(hex(Tok.Col.composerCard, dark), 0x564A5C)
        XCTAssertEqual(seen(Tok.Col.composerEdge, light).alpha, 0, accuracy: 0.001)
        XCTAssertEqual(seen(Tok.Col.composerEdge, dark).alpha, 0.12, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(Contrast.ratio(hex(Tok.Col.textPrimary, dark), 0x564A5C), 7)
    }
}
