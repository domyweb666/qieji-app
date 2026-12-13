@testable import Qieji
import XCTest

/// 成就（2.2 改版第 7 項，2026-12-13 改貼紙版）：從存檔算出達成哪些、第一次只記不跳、好幾張合成一條、
/// 「新」與設定入口小紅點、拿到不收回、清掉歸零、存回手機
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

    // MARK: 16 個

    func testSixteenAchievements() {
        XCTAssertEqual(QiejiAchievements.all.count, 16)
    }

    func testLong30IsLastInWrittenGroup() throws {
        let written = try XCTUnwrap(freshBook().groups.first { $0.title == "記下來" })
        XCTAssertEqual(written.items.last?.id, "long30")
        XCTAssertEqual(written.items.last?.title, "長長一張")
        XCTAssertEqual(written.items.last?.detail, "一張紙寫到 30 行")
    }

    func testStickerNameUsesTheStickersFolder() throws {
        let long = try XCTUnwrap(QiejiAchievements.all.first { $0.id == "long30" })
        XCTAssertEqual(long.sticker, "Stickers/long30")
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
        let counted = QiejiAchievements.lineSteps + QiejiAchievements.longSteps + QiejiAchievements.strikeSteps
        let steps = (counted + QiejiAchievements.noteSteps).map(\.0)
        XCTAssertEqual(Set(ids), Set(steps + ["clearAll", "color", "glyph", "pin", "folder"]))
    }

    // MARK: 長長一張（一張紙寫到 30 行，劃掉的也算）

    func testLong30CountsStruckLines() {
        let earned = QiejiAchievements.earned(book([note("a", lines: lines(30), done: 12)]))
        XCTAssertTrue(earned.contains("long30"))
        XCTAssertEqual(QiejiAchievements.tally(book([note("a", lines: lines(30), done: 30)])).longest, 30)
    }

    func testLong30NeedsThirtyOnOnePaper() {
        // 兩張加起來 40 行也不算：要同一張紙
        let both = book([note("a", lines: lines(29)), note("b", lines: lines(11))])
        XCTAssertFalse(QiejiAchievements.earned(both).contains("long30"))
        XCTAssertEqual(QiejiAchievements.tally(both).longest, 29)
    }

    func testLong30SkipsEmptyAndTutorialLines() {
        var tutorial = Tutorial.note(now: 1000)
        tutorial.items += lines(23).map { Item(text: $0) } + [Item(text: ""), Item(text: "")]
        // 教學紙原本 7 行不算、空的不算：自己寫的只有 23 行
        XCTAssertEqual(QiejiAchievements.tally(book([tutorial])).longest, 23)
        XCTAssertFalse(QiejiAchievements.earned(book([tutorial])).contains("long30"))
    }

    func testLong30IgnoresDeletedPaperAndBinnedLines() {
        var gone = note("a", lines: lines(40))
        gone.deleted = true
        var trimmed = note("b", lines: lines(20))
        trimmed.bin = lines(20).map { Item(text: $0) }
        let tally = QiejiAchievements.tally(book([gone, trimmed]))
        XCTAssertEqual(tally.longest, 20)
        XCTAssertFalse(QiejiAchievements.earned(book([gone, trimmed])).contains("long30"))
    }

    func testLong30CountsPadLines() {
        var pad = note("p")
        pad.kind = "text"
        pad.body = (lines(30) + ["", "  "]).joined(separator: "\n")
        XCTAssertEqual(QiejiAchievements.tally(book([pad])).longest, 30)
        XCTAssertTrue(QiejiAchievements.earned(book([pad])).contains("long30"))
    }

    // MARK: 成就本

    private func freshBook(_ defaults: UserDefaults? = nil) -> AchievementBook {
        AchievementBook(app: "test", all: QiejiAchievements.all, defaults: defaults)
    }

    func testFirstSyncRecordsQuietly() {
        let made = freshBook()
        made.sync(earned: ["line1", "strike1"])
        XCTAssertEqual(made.count, 2)
        XCTAssertTrue(made.banner.isEmpty)
        XCTAssertTrue(made.fresh.isEmpty) // 舊資料本來就夠格的：不掛「新」
        XCTAssertFalse(made.dot) // 也不亮小紅點
    }

    func testLaterUnlocksMergeIntoOneBanner() {
        let made = freshBook()
        made.sync(earned: [])
        made.sync(earned: ["strike1", "line1"])
        XCTAssertEqual(made.banner.map(\.id), ["line1", "strike1"]) // 照成就本的順序
        XCTAssertEqual(made.bannerKey, "line1,strike1")
        // 那一條還在時又拿到新的：併進同一條，key 變了（重新計時）
        made.sync(earned: ["line1", "strike1", "pin"])
        XCTAssertEqual(made.banner.map(\.id), ["line1", "strike1", "pin"])
        made.dismissBanner()
        XCTAssertTrue(made.banner.isEmpty)
        XCTAssertEqual(made.bannerKey, "")
    }

    func testNewUnlocksAreFreshAndLightTheDot() {
        let made = freshBook()
        made.sync(earned: [])
        made.sync(earned: ["line1", "pin"])
        XCTAssertEqual(made.fresh, ["line1", "pin"])
        XCTAssertTrue(made.dot)
        // 進設定看到成就卡：小紅點消，「新」還在
        made.markDotSeen()
        XCTAssertFalse(made.dot)
        XCTAssertTrue(made.isFresh("line1"))
        // 點開那張看過：那張不再是「新」
        made.markSeen("line1")
        XCTAssertFalse(made.isFresh("line1"))
        XCTAssertTrue(made.isFresh("pin"))
        // 收掉那一條不影響「新」和小紅點
        made.dismissBanner()
        XCTAssertTrue(made.isFresh("pin"))
    }

    func testDotLightsAgainForTheNextUnlock() {
        let made = freshBook()
        made.sync(earned: [])
        made.sync(earned: ["line1"])
        made.markDotSeen()
        made.sync(earned: ["line1", "color"])
        XCTAssertTrue(made.dot)
    }

    func testStripPutsUnseenFirstThenNewest() {
        let made = freshBook()
        made.sync(earned: [])
        made.sync(earned: ["line1"], now: Date(timeIntervalSince1970: 100))
        made.sync(earned: ["line1", "pin"], now: Date(timeIntervalSince1970: 200))
        made.markSeen("pin")
        XCTAssertEqual(made.strip.map(\.id), ["line1", "pin"]) // 還沒看過的在前
        made.markSeen("line1")
        XCTAssertEqual(made.strip.map(\.id), ["pin", "line1"]) // 都看過了：新拿到的在前
        // 同一刻拿到的照成就本的順序；沒拿到的不放進那一排
        made.sync(earned: ["line1", "pin", "color", "note3"], now: Date(timeIntervalSince1970: 300))
        XCTAssertEqual(made.strip.map(\.id), ["note3", "color", "pin", "line1"])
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
        made.sync(earned: [])
        made.sync(earned: ["line1"])
        let before = made.epoch
        made.reset()
        XCTAssertEqual(made.count, 0)
        XCTAssertEqual(made.epoch, before + 1)
        XCTAssertTrue(made.banner.isEmpty)
        XCTAssertTrue(made.fresh.isEmpty)
        XCTAssertFalse(made.dot)
        made.sync(earned: ["line1"])
        XCTAssertEqual(made.banner.map(\.id), ["line1"])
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
        XCTAssertTrue(again.fresh.isEmpty)
        XCTAssertFalse(again.dot)
        // 已經對過第一次：再拿到新的會跳那一條、掛「新」、亮小紅點，重開還在
        again.sync(earned: ["line1", "pin"])
        XCTAssertEqual(again.banner.map(\.id), ["pin"])
        let third = freshBook(defaults)
        XCTAssertEqual(third.fresh, ["pin"])
        XCTAssertTrue(third.dot)
        XCTAssertTrue(third.banner.isEmpty) // 那一條不留到下次打開
        third.markSeen("pin")
        third.markDotSeen()
        let fourth = freshBook(defaults)
        XCTAssertTrue(fourth.fresh.isEmpty)
        XCTAssertFalse(fourth.dot)
    }

    func testSavedFreshMustBeUnlocked() throws {
        let suite = "qieji.achievement.tests.fresh"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(["line1": 100.0], forKey: "veggie.achievements.test")
        defaults.set(["line1", "pin", "nope"], forKey: "veggie.achievements.test.fresh")
        XCTAssertEqual(freshBook(defaults).fresh, ["line1"])
    }

    func testGroupsKeepCatalogOrder() {
        XCTAssertEqual(freshBook().groups.map(\.title), ["記下來", "劃掉", "紙"])
    }
}
