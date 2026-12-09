@testable import Qieji
import XCTest

/// 2.2 認紙：切換清單、最近刪除、確認框裡紙的名字（Labels.pick），同名的第二行，上鎖不露字；目錄打開停哪一頁
final class PickLabelTests: XCTestCase {
    private func note(_ id: String, title: String = "", lines: [String] = [], locked: Bool = false) -> Note {
        var made = Note.blank(now: 1000)
        made.id = id
        made.title = title
        made.items = lines.map { Item(text: $0) }
        made.locked = locked
        return made
    }

    private func pad(_ id: String, body: String) -> Note {
        var made = note(id)
        made.kind = "text"
        made.body = body
        return made
    }

    // MARK: 名字

    func testUntitledShowsFirstLine() {
        let pick = Labels.pick(note("a", lines: ["買牛奶跟雞蛋", "衛生紙"]))
        XCTAssertEqual(pick.lead, "未命名・")
        XCTAssertEqual(pick.rest, "買牛奶跟雞蛋")
        XCTAssertTrue(pick.untitled)
        XCTAssertFalse(pick.locked)
        XCTAssertEqual(pick.text, "未命名・買牛奶跟雞蛋")
        XCTAssertEqual(pick.spoken, "未命名，買牛奶跟雞蛋")
        XCTAssertEqual(Labels.pickLabel(note("a", lines: ["買牛奶跟雞蛋"])), "未命名・買牛奶跟雞蛋")
    }

    func testLongFirstLineCutsAtEight() {
        let pick = Labels.pick(note("a", lines: ["週六帶媽媽去看牙醫記得帶健保卡"]))
        XCTAssertEqual(pick.rest, "週六帶媽媽去看牙…")
        XCTAssertEqual(pick.text, "未命名・週六帶媽媽去看牙…")
        XCTAssertEqual(pick.spoken, "未命名，週六帶媽媽去看牙", "VoiceOver 不唸「…」")
    }

    func testSkipsBlankLinesAndReadsPadBody() {
        XCTAssertEqual(Labels.pickLabel(note("a", lines: ["  ", "", " 豆腐 "])), "未命名・豆腐")
        XCTAssertEqual(Labels.pickLabel(pad("p", body: "\n\n新課程第三章想法\n第二行")), "未命名・新課程第三章想法")
    }

    func testEmptyIsJustUntitled() {
        let pick = Labels.pick(note("a", lines: ["", " "]))
        XCTAssertEqual(pick.text, "未命名")
        XCTAssertEqual(pick.rest, "")
        XCTAssertTrue(pick.untitled)
        XCTAssertEqual(pick.spoken, "未命名")
    }

    func testLockedNeverShowsFirstLine() {
        let secret = note("a", lines: ["銀行密碼提示"], locked: true)
        let pick = Labels.pick(secret)
        XCTAssertEqual(pick.text, "未命名")
        XCTAssertEqual(pick.rest, "")
        XCTAssertTrue(pick.locked)
        XCTAssertEqual(pick.spoken, "未命名，已上鎖")
        XCTAssertEqual(Labels.pickLabel(secret), "未命名", "確認框標題、「還原到…」都用這個")
        XCTAssertFalse(Labels.pickLabel(secret).contains("銀行"))
        XCTAssertFalse(pick.spoken.contains("銀行"))
        var lockedPad = pad("p", body: "日記")
        lockedPad.locked = true
        XCTAssertEqual(Labels.pickLabel(lockedPad), "未命名")
    }

    func testNamedKeepsName() {
        let pick = Labels.pick(note("a", title: " 購物 ", lines: ["衛生紙"]))
        XCTAssertEqual(pick.text, "購物")
        XCTAssertFalse(pick.untitled)
        XCTAssertEqual(pick.spoken, "購物")
        let locked = Labels.pick(note("b", title: "日記", lines: ["今天"], locked: true))
        XCTAssertEqual(locked.text, "日記")
        XCTAssertEqual(locked.spoken, "日記，已上鎖")
    }

    // MARK: 同名

    func testSameNames() {
        var gone = note("e", title: "靈感")
        gone.deleted = true
        // 沒取名的（d、f）不算同名；刪掉的不算
        let notes = [
            note("a", title: "購物"),
            note("b", title: " 購物"),
            note("c", title: "靈感"),
            gone,
            note("d"),
            note("f"),
        ]
        XCTAssertEqual(Labels.sameNames(notes), ["購物"])
        XCTAssertEqual(Labels.sameNames([note("a", title: "購物")]), [])
    }

    func testSublineOnlyForSameNamedUnlocked() {
        let same: Set<String> = ["購物"]
        let first = Labels.subline(note("a", title: "購物", lines: ["衛生紙、洗衣精、牙膏"]), sameNames: same)
        XCTAssertEqual(first?.shown, "衛生紙、洗衣精、…")
        XCTAssertEqual(first?.spoken, "衛生紙、洗衣精、")
        XCTAssertEqual(Labels.subline(note("b", title: "購物", lines: ["豆腐"]), sameNames: same)?.shown, "豆腐")
        XCTAssertNil(Labels.subline(note("c", title: "靈感", lines: ["一"]), sameNames: same), "不同名只有一行")
        XCTAssertNil(Labels.subline(note("d", title: "購物", lines: ["密"], locked: true), sameNames: same), "上鎖的不寫第二行")
        XCTAssertNil(Labels.subline(note("e", title: "購物"), sameNames: same), "整張沒字就不出第二行")
        XCTAssertNil(Labels.subline(note("f", lines: ["購物"]), sameNames: same), "沒取名的第一行已經在名字裡")
    }

    // MARK: 目錄打開停哪一頁

    private func entry(_ made: Note) -> Seats.Entry {
        Seats.Entry(id: made.id, note: made, notes: [made])
    }

    func testOpenPageFindsCurrent() {
        let first = note("a"), inner = note("b"), other = note("c"), far = note("d")
        let folder = Seats.Entry(id: "f1", folder: Folder(id: "f1", name: "工作", ids: ["b"]), notes: [inner])
        let pages = [[entry(first), entry(other)], [Seats.Entry(id: "h", isHole: true), folder], [entry(far)]]
        XCTAssertEqual(DirCells.openPage(first, pages: pages), 0)
        XCTAssertEqual(DirCells.openPage(far, pages: pages), 2)
        XCTAssertEqual(DirCells.openPage(inner, pages: pages), 1, "在資料夾裡：停在資料夾那頁")
    }

    func testOpenPageFallsBackToFirst() {
        let far = note("d")
        let pages = [[entry(note("a"))], [entry(far)]]
        XCTAssertEqual(DirCells.openPage(nil, pages: pages), 0)
        XCTAssertEqual(DirCells.openPage(note("x"), pages: pages), 0, "不在目錄裡")
        var text = far
        text.kind = "text"
        XCTAssertEqual(DirCells.openPage(text, pages: pages), 0, "記事本照舊第 1 頁")
        var gone = far
        gone.deleted = true
        XCTAssertEqual(DirCells.openPage(gone, pages: pages), 0)
    }

    func testOpenPageWithRealLayout() {
        var book = Notebook()
        book.notes = (0 ..< 10).map { note("n\($0)", title: "第\($0)張") }
        let list = Seats.seatedLayout(book)
        let pages = DirCells.paginate(list, perPage: 4).map { $0.map { list[$0] } }
        XCTAssertEqual(pages.count, 3)
        guard let last = pages.last?.last?.note else { return XCTFail("最後一頁要有紙") }
        XCTAssertEqual(DirCells.openPage(last, pages: pages), 2)
    }
}
