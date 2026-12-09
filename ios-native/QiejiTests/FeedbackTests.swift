@testable import Qieji
import XCTest

/// 刪掉、搬走、分享記好都說出「哪一行、去哪張」（2.2 第 4 項）：提示條的字、停留規則、搬行模式的磚、分享記好的字
final class FeedbackTests: XCTestCase {
    private struct Rig {
        let store: Store
        let here: Note
        let shop: Note
        let pad: Note
    }

    private func rig() -> Rig {
        var here = Note.blank(color: "purple", now: 1000)
        here.title = "工作"
        here.items = [Item(text: "回信給出版社，確認封面"), Item(text: "買牛奶"), Item(text: "第三行")]
        var shop = Note.blank(color: "orange", now: 1001)
        shop.title = "買菜"
        shop.items = [Item(text: "青蔥")]
        var pad = Note.blank(color: "blue", now: 1002)
        pad.kind = "text"
        pad.title = "週記"
        var book = Notebook()
        book.notes = [here, shop, pad]
        let store = Store(book: book)
        store.open(here.id)
        return Rig(store: store, here: here, shop: shop, pad: pad)
    }

    // MARK: 提示條的字

    func testHeadKeepsEightCharactersAndAddsEllipsis() {
        XCTAssertEqual(ToastText.head("買牛奶跟雞蛋各一盒", 8), "買牛奶跟雞蛋各一…")
        XCTAssertEqual(ToastText.head("買牛奶跟雞蛋", 8), "買牛奶跟雞蛋")
        XCTAssertEqual(ToastText.head("  第一段\n第二段  ", 8), "第一段 第二段")
        XCTAssertEqual(ToastText.head("👨‍👩‍👧貓砂", 2), "👨‍👩‍👧貓…")
        XCTAssertEqual(ToastText.spokenHead("買牛奶跟雞蛋各一盒"), "買牛奶跟雞蛋各一")
    }

    func testBinnedLineFallsBackStepByStep() {
        XCTAssertEqual(ToastText.binnedLine("買牛奶跟雞蛋各一盒"), [
            "「買牛奶跟雞蛋各一…」移到最近刪除",
            "「買牛奶跟雞蛋各一…」已刪除",
            "「買牛奶跟雞…」已刪除",
            "「買牛奶…」已刪除",
        ])
        // 短的不重複
        XCTAssertEqual(ToastText.binnedLine("貓砂"), ["「貓砂」移到最近刪除", "「貓砂」已刪除"])
    }

    func testDeletingALineNamesItAndUsesItsPaperColor() throws {
        let rig = rig()
        let line = rig.here.items[0]
        rig.store.binLine(line.id)
        let toast = try XCTUnwrap(rig.store.toast)
        XCTAssertEqual(toast.text, "「回信給出版社，確…」移到最近刪除")
        XCTAssertEqual(toast.fits.last, "「回信給…」已刪除")
        XCTAssertEqual(toast.tint, "purple")
        XCTAssertEqual(toast.spoken, "「回信給出版社，確」移到最近刪除")
        try XCTUnwrap(toast.undo)()
        XCTAssertEqual(rig.store.current?.items.first?.id, line.id)
    }

    func testAddingALineStillShowsNoToast() {
        let rig = rig()
        rig.store.addTop("新的一行")
        XCTAssertNil(rig.store.toast) // L13：記一行不跳提示
    }

    func testDeletingAWholePaperUsesPickLabel() throws {
        var blank = Note.blank(color: "green", now: 1000)
        blank.items = [Item(text: "買牛奶跟雞蛋各一盒")]
        var book = Notebook()
        book.notes = [blank, Note.blank(now: 900)]
        let store = Store(book: book)
        store.trashNote(blank.id)
        let toast = try XCTUnwrap(store.toast)
        XCTAssertEqual(toast.text, "「未命名・買牛奶跟雞蛋各一…」移到最近刪除")
        XCTAssertEqual(toast.tint, "green")
        XCTAssertNotNil(toast.undo)
    }

    func testPlainToastsKeepTheirText() {
        let toast = Store.Toast(text: Words.copied)
        XCTAssertEqual(toast.fits, [Words.copied])
        XCTAssertNil(toast.tint)
        XCTAssertNil(toast.undo)
    }

    // MARK: 停留規則

    func testUndoToastStaysFiveSecondsAndPausesUnderFinger() {
        var clock = ToastClock(undo: true, at: 100)
        XCTAssertEqual(clock.left(at: 100), 5)
        XCTAssertEqual(clock.left(at: 102), 3, accuracy: 0.001)
        clock.hold(at: 102)
        XCTAssertTrue(clock.held)
        XCTAssertEqual(clock.left(at: 150), 3, accuracy: 0.001) // 按著不算
        clock.release(at: 150)
        XCTAssertEqual(clock.left(at: 151), 2, accuracy: 0.001)
        XCTAssertEqual(clock.left(at: 200), 0)
    }

    func testPlainToastStaysAsBefore() {
        let clock = ToastClock(undo: false, at: 0)
        XCTAssertEqual(clock.total, Tok.Timing.toastStay)
        XCTAssertEqual(clock.total, 3.5)
    }

    func testVoiceOverWaitsOnlyForUndoToasts() {
        XCTAssertTrue(ToastClock.waits(undo: true, voiceOver: true))
        XCTAssertFalse(ToastClock.waits(undo: true, voiceOver: false))
        XCTAssertFalse(ToastClock.waits(undo: false, voiceOver: true))
    }

    // MARK: 搬行模式

    func testMoveBlockForCurrentAndPad() {
        let rig = rig()
        XCTAssertEqual(MoveBlock.of(rig.here, current: rig.here.id), .here)
        XCTAssertEqual(MoveBlock.of(rig.pad, current: rig.here.id), .pad)
        XCTAssertNil(MoveBlock.of(rig.shop, current: rig.here.id))
        XCTAssertEqual(MoveBlock.here.label, "就在這張")
        XCTAssertEqual(MoveBlock.pad.label, "記事本放不了")
        XCTAssertEqual(Words.moveBlockedVoice("工作", MoveBlock.here.label), "工作，就在這張，不能搬")
    }

    func testTilesShowBlockedOnlyInMoveMode() {
        let rig = rig()
        let model = DirModel(store: rig.store)
        model.settle()
        let moving = DirPage(items: model.entries, currentID: rig.here.id, editing: false, dragID: nil, cell: 80, moving: true)
        let slots = Dictionary(uniqueKeysWithValues: moving.slots(model).map { ($0.entry.id, $0) })
        XCTAssertEqual(slots[rig.here.id]?.blocked, .here)
        XCTAssertEqual(slots[rig.pad.id]?.blocked, .pad)
        XCTAssertNil(slots[rig.shop.id]?.blocked)
        let plain = DirPage(items: model.entries, currentID: rig.here.id, editing: false, dragID: nil, cell: 80)
        XCTAssertTrue(plain.slots(model).allSatisfy { $0.blocked == nil })
    }

    func testPickingCurrentOrPadDoesNothing() {
        let rig = rig()
        let model = DirModel(store: rig.store)
        let line = rig.here.items[1]
        model.moveLine = line.id
        XCTAssertEqual(model.moveBlock(rig.here), .here)
        model.pick(rig.here.id)
        model.pick(rig.pad.id)
        XCTAssertEqual(rig.store.current?.items.map(\.id), rig.here.items.map(\.id))
        XCTAssertEqual(rig.store.book.note(rig.pad.id)?.items, [])
        XCTAssertNil(rig.store.toast)
        XCTAssertEqual(model.moveLine, line.id)
        model.moveLine = nil
        XCTAssertNil(model.moveBlock(rig.here)) // 不是搬行模式
    }

    func testStoreRefusesToMoveIntoPad() {
        let rig = rig()
        _ = rig.store.moveLine(rig.here.items[0].id, to: rig.pad.id)
        XCTAssertEqual(rig.store.current?.items.count, 3)
        XCTAssertEqual(rig.store.book.note(rig.pad.id)?.items, [])
    }

    func testMovedToastNamesDestinationAndUndoPutsLineBack() throws {
        let rig = rig()
        let line = rig.here.items[1]
        XCTAssertTrue(rig.store.moveLine(line.id, to: rig.shop.id))
        XCTAssertEqual(rig.store.book.note(rig.shop.id)?.items.first?.id, line.id)
        let toast = try XCTUnwrap(rig.store.toast)
        XCTAssertEqual(toast.text, "搬到〈買菜〉")
        XCTAssertEqual(toast.tint, "orange") // 目的地的磚色
        try XCTUnwrap(toast.undo)()
        XCTAssertEqual(rig.store.current?.items.map(\.id), rig.here.items.map(\.id)) // 回到原位（第 2 行）
        XCTAssertEqual(rig.store.book.note(rig.shop.id)?.items.map(\.text), ["青蔥"])
    }

    func testMoveHeadQuotesTheLine() {
        XCTAssertEqual(Words.moveLine(ToastText.head("回信給出版社，確認封面", ToastText.headLong)), "「回信給出版社，確…」")
    }

    // MARK: 分享記好

    func testShareSavedWords() {
        XCTAssertEqual(ShareText.savedLead(rows: 1), "記到")
        XCTAssertEqual(ShareText.savedLead(rows: 3), "3 行記到")
        XCTAssertEqual(ShareText.saved("購物", rows: 1), "記到 購物")
        XCTAssertEqual(ShareText.saved("購物", rows: 3), "3 行記到 購物")
        XCTAssertEqual(ShareText.saved(nil, rows: 1), "記到 茄記")
    }
}
