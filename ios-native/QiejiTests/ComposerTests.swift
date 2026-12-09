@testable import Qieji
import XCTest

/// 2.2 改版第 2 項 A：框裡的字跟字級走、收鍵盤再開輸入法照上次的
final class ComposerTests: XCTestCase {
    // MARK: 字級

    /// 四段字級的倍率照定案：小 0.88、標準 1、大 1.15、特大 1.3
    func testTextSizeChoicesAreTheAgreedScales() {
        let agreed: [CGFloat] = [0.88, 1, 1.15, 1.3]
        XCTAssertEqual(TextSize.choices.count, agreed.count)
        for (choice, want) in zip(TextSize.choices, agreed) {
            XCTAssertEqual(choice.scale, want, choice.label)
        }
    }

    /// 框裡的字跟紙上那一行一樣大：打字時和記下後同一個點數，記完那一下不跳
    func testComposerFontMatchesPaperLineAtEveryScale() {
        let body = Tok.Font.lineUI.pointSize
        for choice in TextSize.choices {
            let typing = ComposerHost.font(choice.scale).pointSize
            let kept = LineLook(key: "yellow", scale: choice.scale).font.pointSize
            XCTAssertEqual(typing, kept, accuracy: 0.001, choice.label)
            XCTAssertEqual(typing, body * choice.scale, accuracy: 0.001, choice.label)
        }
    }

    /// 特大比標準大、小比標準小（不是反過來乘）
    func testComposerFontGrowsWithScale() {
        let sizes = TextSize.choices.map { ComposerHost.font($0.scale).pointSize }
        XCTAssertEqual(sizes, sizes.sorted())
        XCTAssertEqual(ComposerHost.font(1).pointSize, Tok.Font.lineUI.pointSize, accuracy: 0.001)
    }

    // MARK: 輸入法記憶

    /// 注音、英文、日文都記；表情、聽寫、沒有的不記（再開時跳出表情鍵盤更煩）
    func testOnlyRealKeyboardsAreWorthKeeping() {
        XCTAssertTrue(InputMemory.worth("zh-Hant"))
        XCTAssertTrue(InputMemory.worth("en-US"))
        XCTAssertTrue(InputMemory.worth("ja-JP"))
        XCTAssertFalse(InputMemory.worth("emoji"))
        XCTAssertFalse(InputMemory.worth("dictation"))
        XCTAssertFalse(InputMemory.worth(""))
        XCTAssertFalse(InputMemory.worth(nil))
    }

    /// 記著的輸入法還在手機的鍵盤清單裡才用；在設定裡刪掉了就照系統的
    func testKeptKeyboardIsUsedOnlyWhileStillInstalled() {
        let phone: [String?] = ["zh-Hant", "en-US", "emoji"]
        XCTAssertTrue(InputMemory.usable("zh-Hant", active: phone))
        XCTAssertTrue(InputMemory.usable("en-US", active: phone))
        XCTAssertFalse(InputMemory.usable("ja-JP", active: phone))
        XCTAssertFalse(InputMemory.usable("emoji", active: phone))
        XCTAssertFalse(InputMemory.usable(nil, active: phone + [nil]))
        XCTAssertFalse(InputMemory.usable("zh-Hant", active: []))
    }
}
