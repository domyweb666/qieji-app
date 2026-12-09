@testable import Qieji
import XCTest

/// 2.2 第 5 項：紙的 ⋯ 選單重排（頂排三件、顏色 ›、分組、「所有清單都會換」），條件照 2.1；色名印蔬菜名
final class PaperMenuTests: XCTestCase {
    private typealias Part = PaperMenuPlan.Part

    private func list(_ texts: [String], done: Int = 0) -> Note {
        var note = Note.blank(color: "orange", now: 0)
        note.items = texts.enumerated().map { Item(text: $1, done: $0 < done) }
        return note
    }

    func testFullOrderTopToBottom() {
        var note = list(["牛奶", "雞蛋", "燈泡"], done: 1)
        note.cover = "cover-1"
        let parts = PaperMenuPlan.parts(note, full: true, lockedNow: false)
        XCTAssertEqual(parts, [
            Part(items: [.pin, .share, .copyAll], row: true),
            Part(items: [.color]),
            Part(items: [.rename, .cover, .coverRemove, .lock]),
            Part(items: [.reverse, .unstrikeAll, .clearDone]),
            Part(title: "所有清單都會換", items: [.textSize, .texture]),
            Part(items: [.settings]),
            Part(items: [.delete]),
        ])
    }

    func testFreeHidesFullOnlyItems() {
        let parts = PaperMenuPlan.parts(list(["牛奶", "雞蛋"]), full: false, lockedNow: false)
        XCTAssertEqual(parts, [
            Part(items: [.pin, .share, .copyAll], row: true),
            Part(items: [.color]),
            Part(items: [.rename]),
            Part(items: [.reverse]),
            Part(title: Words.allListsChange, items: [.texture]),
            Part(items: [.settings]),
            Part(items: [.delete]),
        ])
    }

    /// 退款之後：已經放好的封面、上了的鎖照樣拿得掉
    func testFreeStillRemovesCoverAndLock() {
        var note = list([])
        note.cover = "cover-1"
        note.locked = true
        let paper = PaperMenuPlan.parts(note, full: false, lockedNow: false)[2]
        XCTAssertEqual(paper.items, [.rename, .coverRemove, .lock])
    }

    /// 上鎖還沒驗過：分享、複製、封面、整理那組都不列；顏色、改名字、解除上鎖、設定、刪除照舊
    func testLockedNowHidesContent() {
        var note = list(["牛奶", "雞蛋"], done: 1)
        note.locked = true
        note.cover = "cover-1"
        let parts = PaperMenuPlan.parts(note, full: true, lockedNow: true)
        XCTAssertEqual(parts, [
            Part(items: [.pin], row: true),
            Part(items: [.color]),
            Part(items: [.rename, .lock]),
            Part(title: Words.allListsChange, items: [.textSize, .texture]),
            Part(items: [.settings]),
            Part(items: [.delete]),
        ])
    }

    /// 記事本沒有整理那組；一行以下也沒有
    func testTidyGroupNeedsLines() {
        var pad = list(["一", "二"], done: 1)
        pad.kind = "text"
        XCTAssertFalse(PaperMenuPlan.parts(pad, full: true, lockedNow: false).flatMap(\.items).contains(.reverse))
        XCTAssertFalse(PaperMenuPlan.parts(pad, full: true, lockedNow: false).flatMap(\.items).contains(.clearDone))
        let one = PaperMenuPlan.parts(list(["一"]), full: true, lockedNow: false).flatMap(\.items)
        XCTAssertFalse(one.contains(.reverse))
        XCTAssertFalse(one.contains(.unstrikeAll))
        let oneDone = PaperMenuPlan.parts(list(["一"], done: 1), full: true, lockedNow: false).flatMap(\.items)
        let tidy: [PaperMenuPlan.Item] = [.reverse, .unstrikeAll, .clearDone]
        XCTAssertEqual(oneDone.filter { tidy.contains($0) }, [.unstrikeAll, .clearDone])
    }

    /// 2.1 每一項都還在（一樣都沒砍）
    func testNothingDropped() {
        var note = list(["牛奶", "雞蛋"], done: 1)
        note.cover = "cover-1"
        let items = PaperMenuPlan.parts(note, full: true, lockedNow: false).flatMap(\.items)
        let all: [PaperMenuPlan.Item] = [
            .pin, .share, .copyAll, .color, .rename, .cover, .coverRemove, .lock,
            .reverse, .unstrikeAll, .clearDone, .textSize, .texture, .settings, .delete,
        ]
        XCTAssertEqual(items, all)
    }

    func testColorNamesInOrder() {
        XCTAssertEqual(
            NoteColor.keys.map(ColorName.name),
            ["茄子", "玉米", "紅蘿蔔", "甜椒", "藍莓", "青蔥", "香菇", "黑豆", "白蘿蔔"]
        )
        XCTAssertEqual(ColorName.voice("orange"), "橘色（紅蘿蔔）")
        // 不認得的 key 畫成玉米（Tok.note），名字也寫玉米
        XCTAssertEqual(ColorName.name("nope"), "玉米")
    }

    func testColorDotIsOriginalTwelvePoints() {
        let image = ColorDot.image("white", dark: false)
        XCTAssertEqual(image.size, CGSize(width: Tok.Shape.menuDot, height: Tok.Shape.menuDot))
        XCTAssertEqual(image.renderingMode, .alwaysOriginal)
    }
}
