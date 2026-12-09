@testable import Qieji
import XCTest

/// 2.2 第 3 項搜尋（入口 A）：名字符合的排前面、每組先列 3 行、計數與沒結果的字、從結果點進紙再開目錄帶回上次的字
final class SearchResultsTests: XCTestCase {
    private func hit(_ id: String, title: Bool, lines count: Int) -> Seats.LineHit {
        var note = Note.blank(now: 1000)
        note.id = id
        let lines = (0 ..< count).map { Item(id: "\(id)-\($0)", text: "行 \($0)") }
        return Seats.LineHit(note: note, title: title, lines: lines)
    }

    // MARK: 排序與收合

    func testNameHitsComeFirstOthersKeepOrder() {
        let hits = [
            hit("a", title: false, lines: 2),
            hit("b", title: true, lines: 1),
            hit("c", title: false, lines: 1),
            hit("d", title: true, lines: 0),
        ]
        XCTAssertEqual(SearchShelf.order(hits).map(\.note.id), ["b", "d", "a", "c"])
        XCTAssertTrue(SearchShelf.order([]).isEmpty)
    }

    func testGroupShowsThreeLinesThenTheRest() {
        let five = hit("a", title: false, lines: 5)
        XCTAssertEqual(SearchShelf.shown(five, open: false).map(\.id), ["a-0", "a-1", "a-2"])
        XCTAssertEqual(SearchShelf.shown(five, open: true).count, 5)
        XCTAssertEqual(SearchShelf.hidden(five), 2)
        let three = hit("b", title: false, lines: 3)
        XCTAssertEqual(SearchShelf.shown(three, open: false).count, 3)
        XCTAssertEqual(SearchShelf.hidden(three), 0, "剛好 3 行不出「再看」")
        XCTAssertEqual(SearchShelf.hidden(hit("c", title: true, lines: 0)), 0)
        XCTAssertEqual(SearchShelf.lineCount([five, three, hit("c", title: true, lines: 0)]), 8)
    }

    // MARK: 字

    func testCountWords() {
        XCTAssertEqual(Words.searchFound(lines: 7, notes: 3), "找到 7 行，在 3 張清單")
        XCTAssertEqual(Words.searchFound(lines: 0, notes: 2), "找到 2 張清單", "只有名字符合，不寫「0 行」")
        XCTAssertEqual(Words.hitCount(lines: 3, title: false), "3 行")
        XCTAssertEqual(Words.hitCount(lines: 5, title: true), "名字符合・5 行")
        XCTAssertEqual(Words.hitCount(lines: 0, title: true), "名字符合")
        XCTAssertEqual(Words.moreLines(2), "再看 2 行")
        XCTAssertEqual(Words.foldLines, "收起")
        XCTAssertEqual(Words.moreVoice("讀書筆記", 2), "讀書筆記，再看 2 行")
        XCTAssertEqual(Words.foldVoice("讀書筆記"), "讀書筆記，收起")
    }

    func testNothingFoundWords() {
        XCTAssertEqual(Words.searchNone("發票"), "找不到「發票」")
        XCTAssertEqual(Words.searchNoneTip, "換個字試試，或到最近刪除找")
    }

    // MARK: 目錄裡的搜尋

    private struct Shelf {
        let store: Store
        let model: DirModel
        let work: String // 「工作」：三行有「書」
        let read: String // 「讀書筆記」：名字有「書」，五行有
        let other: String // 「購物」：沒有「書」
    }

    private func makeShelf() -> Shelf {
        let store = Store()
        func make(_ title: String, _ lines: [String]) -> String {
            let id = store.makeNote(hole: nil, after: nil)
            store.setTitle(id, title)
            store.editNote(id) { $0.items = lines.map { Item(text: $0) } }
            return id
        }
        let work = make("工作", ["回信確認新書封面", "書單寄給阿凱", "把書稿寄出", "開會"])
        let read = make("讀書筆記", ["借那本書", "書裡說一次只做一件事", "下週六還書", "書櫃", "看完的書"])
        let other = make("購物", ["牛奶", "雞蛋"])
        let model = DirModel(store: store)
        model.open()
        return Shelf(store: store, model: model, work: work, read: read, other: other)
    }

    /// 點了一張、目錄收完（收完會把搜尋的字清掉）
    private func leave(_ model: DirModel) {
        model.shown = false
        model.isOpen = false
        model.query = ""
    }

    func testNameHitGroupLeadsInDirectory() {
        let shelf = makeShelf()
        shelf.model.query = "書"
        let hits = shelf.model.searchHits()
        XCTAssertEqual(hits.map(\.note.id), [shelf.read, shelf.work])
        XCTAssertEqual(hits.first?.title, true)
        XCTAssertEqual(hits.map(\.lines.count), [5, 3])
        XCTAssertEqual(SearchShelf.lineCount(hits), 8)
    }

    /// 從結果點進紙、再開目錄：框裡帶回那次的字，等第一次點進框全選
    func testPickingAResultBringsWordsBack() {
        let shelf = makeShelf(), model = shelf.model
        model.query = "書"
        model.pick(shelf.work)
        leave(model)
        model.open()
        XCTAssertEqual(model.query, "書")
        XCTAssertEqual(model.searchBox.typed, "書", "框裡看得到帶回來的字")
        XCTAssertTrue(model.searchBox.selectOnFocus)
        XCTAssertTrue(model.searching)
    }

    /// 點磚進來的（不是從結果）：照舊空的
    func testPickingATileStartsEmpty() {
        let shelf = makeShelf(), model = shelf.model
        model.pick(shelf.work)
        leave(model)
        model.open()
        XCTAssertEqual(model.query, "")
        XCTAssertFalse(model.searchBox.selectOnFocus)
    }

    /// 從結果進來、後來換到別張：不帶
    func testSwitchingAwayForgetsWords() {
        let shelf = makeShelf(), model = shelf.model
        model.query = "書"
        model.pick(shelf.work)
        leave(model)
        shelf.store.open(shelf.other)
        model.open()
        XCTAssertEqual(model.query, "")
    }

    /// 帶回來之後按 × 結束搜尋：字清掉，下次再開也不帶
    func testEndSearchForgetsWords() {
        let shelf = makeShelf(), model = shelf.model
        model.query = "書"
        model.pick(shelf.work)
        leave(model)
        model.open()
        model.endSearch()
        XCTAssertEqual(model.query, "")
        XCTAssertEqual(model.searchBox.typed, "")
        XCTAssertFalse(model.searchBox.selectOnFocus)
        leave(model)
        model.open()
        XCTAssertEqual(model.query, "")
    }

    /// 自己把字刪光也算結束搜尋：下次不帶
    func testClearingByHandForgetsWords() {
        let shelf = makeShelf(), model = shelf.model
        model.query = "書"
        model.pick(shelf.work)
        leave(model)
        model.open()
        model.searchTyped("")
        XCTAssertEqual(model.query, "")
        leave(model)
        model.open()
        XCTAssertEqual(model.query, "")
    }

    /// 搬行模式打開：不帶
    func testMoveModeDoesNotBringWordsBack() {
        let shelf = makeShelf(), model = shelf.model
        model.query = "書"
        model.pick(shelf.work)
        leave(model)
        model.open(move: "某一行")
        XCTAssertEqual(model.query, "")
    }

    /// 手打的字（沒在組字）直接換結果；框裡的字跟著
    func testTypingChangesResults() {
        let shelf = makeShelf(), model = shelf.model
        model.searchTyped("牛")
        XCTAssertEqual(model.query, "牛")
        XCTAssertEqual(model.searchBox.typed, "牛")
        XCTAssertEqual(model.searchHits().map(\.note.id), [shelf.other])
        // 程式改的字（收起、帶回）框裡也跟著
        model.query = ""
        XCTAssertEqual(model.searchBox.typed, "")
    }
}
