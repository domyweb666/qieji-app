@testable import Qieji
import UIKit
import XCTest

/// 2.2 第 6 項：手勢看得出、學得到（色帶圖示、▾ 跟面板轉、設定的手勢頁、再拿一張教學紙）
final class GestureTests: XCTestCase {
    // MARK: 教學紙

    func testTutorialFifthLineHasAnEnd() {
        XCTAssertEqual(Tutorial.lines.count, 7)
        XCTAssertEqual(Tutorial.lines[4], "按住右邊的小點點，把這行拖到最上面")
        XCTAssertEqual(Tutorial.note(now: 1).items.map(\.text), Tutorial.lines)
        XCTAssertTrue(Tutorial.isUntouched(Tutorial.note(now: 1)))
    }

    /// 只改之後新建的：已經在手機上、沒動過的舊版那張照樣算沒動過（不上傳、換手機時照樣拿掉）
    func testOldTutorialStillCountsAsUntouched() {
        XCTAssertEqual(Tutorial.linesBefore22[4], "按住右邊的小點點上下拖，換順序")
        XCTAssertEqual(zip(Tutorial.lines, Tutorial.linesBefore22).filter { $0 != $1 }.count, 1)
        var old = Tutorial.note(now: 1)
        old.items = Tutorial.linesBefore22.map { Item(text: $0) }
        XCTAssertTrue(Tutorial.isUntouched(old))
        old.items[4].done = true
        XCTAssertFalse(Tutorial.isUntouched(old))
    }

    /// 再拿的那張是使用者自己要的：七行一樣，但不算沒動過；記號寫進存檔、讀回來還在
    func testAgainIsNotUntouchedAndKeepsItsMark() {
        let again = Tutorial.again(now: 1)
        XCTAssertEqual(again.title, Tutorial.title)
        XCTAssertEqual(again.items.map(\.text), Tutorial.lines)
        XCTAssertFalse(Tutorial.isUntouched(again))
        guard case let .object(dict) = NoteCoding.json(again) else {
            return XCTFail("存檔要是一個物件")
        }
        let back = NoteCoding.note(dict)
        XCTAssertEqual(back.extra[Tutorial.againKey], JSONValue.bool(true))
        XCTAssertFalse(Tutorial.isUntouched(back))
    }

    /// 開著 iCloud、雲上有真的紙：第一次那張照舊拿掉，再拿的那張留著
    func testAgainSurvivesMergeWithCloud() {
        var real = Note.blank(now: 1)
        real.title = "甲"
        real.items = [Item(text: "買牛奶")]
        var book = Notebook()
        book.notes = [Tutorial.note(now: 2), Tutorial.again(now: 3)]
        let res = Sync.mergeCloud(&book, cloud: [real], gone: nil, now: 10)
        XCTAssertEqual(res.spare, 1)
        XCTAssertEqual(book.notes.filter { $0.extra[Tutorial.againKey] != nil }.count, 1)
        XCTAssertTrue(book.notes.contains { $0.id == real.id })
    }

    /// 放進目錄第一個空位、不換紙、提示條說放好了
    func testGiveTutorialTakesFirstHole() {
        var first = Note.blank(now: 1)
        first.title = "甲"
        first.items = [Item(text: "一")]
        var second = Note.blank(now: 2)
        second.title = "乙"
        second.items = [Item(text: "二")]
        var book = Notebook()
        book.notes = [first, second]
        book.order = [first.id, ".hole", second.id]
        let store = Store(book: book)
        let before = store.currentID
        store.giveTutorial()
        let given = store.book.notes.first { $0.extra[Tutorial.againKey] != nil }
        XCTAssertEqual(given?.items.map(\.text), Tutorial.lines)
        XCTAssertEqual((store.book.order ?? []).filter { !Seats.isBreak($0) }, [first.id, given?.id ?? "", second.id])
        XCTAssertEqual(store.currentID, before)
        XCTAssertEqual(store.toast?.text, Words.tutorialBack)
    }

    // MARK: 設定的手勢頁

    func testGestureGuideReadsLikeTheSpec() {
        XCTAssertEqual(GestureGuide.pairs.map(\.act), ["劃掉", "刪掉", "改字", "更多動作", "排順序", "換一張"])
        XCTAssertEqual(GestureGuide.pairs.map(\.how), ["往右滑", "往左滑", "點一下", "按住", "拖右邊的小點點", "點左上的名字"])
        XCTAssertEqual(Words.tutorialAgain, "再拿一張「從這裡開始」")
        XCTAssertNotNil(UIImage(systemName: "hand.tap"))
    }

    // MARK: 色帶圖示

    /// 跟按住一行的選單同一組
    func testSwipeMarksMatchRowMenu() {
        XCTAssertEqual(SwipeMark.icon(right: true, struck: false), "strikethrough")
        XCTAssertEqual(SwipeMark.icon(right: true, struck: true), "arrow.uturn.backward")
        XCTAssertEqual(SwipeMark.icon(right: false, struck: false), "trash")
        XCTAssertEqual(SwipeMark.icon(right: false, struck: true), "trash")
        for name in ["strikethrough", "arrow.uturn.backward", "trash"] {
            XCTAssertNotNil(UIImage(systemName: name), name)
        }
    }

    // MARK: ▾ 跟面板轉

    func testChevronTurnFollowsPull() {
        XCTAssertEqual(ChevronTurn.amount(pulled: 0, span: 400), 1)
        XCTAssertEqual(ChevronTurn.amount(pulled: 100, span: 400), 0.75, accuracy: 0.0001)
        XCTAssertEqual(ChevronTurn.amount(pulled: 400, span: 400), 0)
        XCTAssertEqual(ChevronTurn.amount(pulled: 900, span: 400), 0)
        XCTAssertEqual(ChevronTurn.amount(pulled: -30, span: 400), 1)
        XCTAssertEqual(ChevronTurn.amount(pulled: 50, span: 0), 0)
        XCTAssertEqual(ChevronTurn.radians(0), 0)
        XCTAssertEqual(ChevronTurn.radians(0.5), .pi / 2, accuracy: 0.0001)
        XCTAssertEqual(ChevronTurn.radians(1), .pi, accuracy: 0.0001)
        XCTAssertEqual(ChevronTurn.radians(3), .pi, accuracy: 0.0001)
    }
}
