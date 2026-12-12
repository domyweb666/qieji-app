@testable import Qieji
import XCTest

/// 成就（2.2 改版第 7 項）：從存檔算出達成哪些、第一次只記不跳、拿到不收回、清掉歸零、存回手機
final class AchievementTests: XCTestCase {
    private func note(_ id: String, lines: [String] = [], done: Int = 0, color: String = "yellow") -> Note {
        var made = Note.blank(color: color, now: 1000)
        made.id = id
        made.items = lines.enumerated().map { Item(id: "\(id)-\($0.offset)", text: $0.element, done: $0.offset < done) }
        return made
    }

    private func book(_ notes: [Note], folders: [Folder]? = nil) -> Notebook {
        var made = Notebook()
        made.notes = notes
        made.folders = folders
        return made
    }

    private func lines(_ count: Int) -> [String] {
        (0 ..< count).map { "第 \($0) 件事" }
    }

    // MARK: 算出達成哪些

    func testUntouchedTutorialEarnsNothing() {
        XCTAssertEqual(QiejiAchievements.earned(book([Tutorial.note(now: 1000)])), [])
    }

    func testTutorialLinesDoNotCountAsWrittenButStrikesDo() {
        var tutorial = Tutorial.note(now: 1000)
        tutorial.items[0].done = true
        let earned = QiejiAchievements.earned(book([tutorial]))
        XCTAssertTrue(earned.contains("strike1"))
        XCTAssertFalse(earned.contains("line1"))
    }

    func testLineSteps() {
        let earned = QiejiAchievements.earned(book([note("a", lines: lines(100))]))
        XCTAssertTrue(earned.isSuperset(of: ["line1", "line10", "line100"]))
        XCTAssertFalse(earned.contains("line500"))
    }

    func testBinnedLinesStillCount() {
        var paper = note("a", lines: lines(5))
        paper.bin = lines(5).map { Item(text: $0, done: true) }
        let tally = QiejiAchievements.tally(book([paper]))
        XCTAssertEqual(tally.lines, 10)
        XCTAssertEqual(tally.struck, 5)
    }

    func testPadBodyLinesCount() {
        var pad = note("p")
        pad.kind = "text"
        pad.body = "第一行\n\n   \n第二行"
        XCTAssertEqual(QiejiAchievements.tally(book([pad])).lines, 2)
    }

    func testEmptyLinesDoNotCount() {
        XCTAssertEqual(QiejiAchievements.tally(book([note("a", lines: ["", "", "有字"])])).lines, 1)
    }

    func testStrikeSteps() {
        let earned = QiejiAchievements.earned(book([note("a", lines: lines(40), done: 30)]))
        XCTAssertTrue(earned.isSuperset(of: ["strike1", "strike30"]))
        XCTAssertFalse(earned.contains("strike300"))
    }

    func testClearAllNeedsFiveAllStruck() {
        XCTAssertFalse(QiejiAchievements.earned(book([note("a", lines: lines(4), done: 4)])).contains("clearAll"))
        XCTAssertFalse(QiejiAchievements.earned(book([note("a", lines: lines(5), done: 4)])).contains("clearAll"))
        XCTAssertTrue(QiejiAchievements.earned(book([note("a", lines: lines(5), done: 5)])).contains("clearAll"))
    }

    func testDeletedPaperIsNotCountedAsAPaper() {
        var gone = note("c", lines: ["x"])
        gone.deleted = true
        gone.pinned = true
        let tally = QiejiAchievements.tally(book([note("a"), note("b"), gone, Tutorial.note(now: 1000)]))
        XCTAssertEqual(tally.notes, 2)
        XCTAssertFalse(tally.pin)
        XCTAssertEqual(tally.lines, 1) // 最近刪除裡那張寫過的照算
    }

    func testPaperFlags() {
        var glyph = note("b")
        glyph.glyph = "書"
        var pinned = note("c")
        pinned.pinned = true
        let earned = QiejiAchievements.earned(book(
            [note("a", color: "blue"), glyph, pinned],
            folders: [Folder(id: "f", name: "", ids: ["a", "b"])]
        ))
        XCTAssertTrue(earned.isSuperset(of: ["color", "glyph", "pin", "folder", "note3"]))
        XCTAssertFalse(earned.contains("note10"))
    }

    func testEveryIdIsListedOnce() {
        let ids = QiejiAchievements.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
        let steps = (QiejiAchievements.lineSteps + QiejiAchievements.strikeSteps + QiejiAchievements.noteSteps).map(\.0)
        XCTAssertTrue(Set(ids).isSuperset(of: steps + ["clearAll", "color", "glyph", "pin", "folder"]))
    }

    // MARK: 成就本

    private func freshBook(_ defaults: UserDefaults? = nil) -> AchievementBook {
        AchievementBook(app: "test", all: QiejiAchievements.all, defaults: defaults)
    }

    func testFirstSyncRecordsQuietly() {
        let made = freshBook()
        made.sync(earned: ["line1", "strike1"])
        XCTAssertEqual(made.count, 2)
        XCTAssertNil(made.banner)
    }

    func testLaterUnlocksQueueOneBannerAtATime() {
        let made = freshBook()
        made.sync(earned: [])
        made.sync(earned: ["line1", "strike1"])
        XCTAssertEqual(made.banner?.id, "line1")
        made.dismissBanner()
        XCTAssertEqual(made.banner?.id, "strike1")
        made.dismissBanner()
        XCTAssertNil(made.banner)
    }

    func testUnlockIsNeverTakenBack() {
        let made = freshBook()
        made.sync(earned: ["line1"])
        made.sync(earned: [])
        XCTAssertTrue(made.isUnlocked("line1"))
    }

    func testUnknownIdsAreIgnored() {
        let made = freshBook()
        made.sync(earned: ["nope"])
        XCTAssertEqual(made.count, 0)
    }

    func testResetClearsAndLaterUnlocksShowBanner() {
        let made = freshBook()
        made.sync(earned: ["line1"])
        let before = made.epoch
        made.reset()
        XCTAssertEqual(made.count, 0)
        XCTAssertEqual(made.epoch, before + 1)
        made.sync(earned: ["line1"])
        XCTAssertEqual(made.banner?.id, "line1")
    }

    func testSavedAndReadBack() throws {
        let suite = "qieji.achievement.tests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = freshBook(defaults)
        first.sync(earned: ["line1"], now: Date(timeIntervalSince1970: 5000))
        let again = freshBook(defaults)
        XCTAssertEqual(again.unlockedAt("line1"), Date(timeIntervalSince1970: 5000))
        // 已經對過第一次：再拿到新的會跳提示
        again.sync(earned: ["line1", "pin"])
        XCTAssertEqual(again.banner?.id, "pin")
    }

    func testGroupsKeepCatalogOrder() {
        XCTAssertEqual(freshBook().groups.map(\.title), ["記下來", "劃掉", "紙"])
    }
}
