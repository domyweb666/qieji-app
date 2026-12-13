import Foundation

// 成就（多米 2026-12-10 改版清單第 7 項「茄記也可以增加成就」）。
// 做法照蔬菜家族共用規格（薯記 docs/成就系統-共用規格.md）：
// - 只數做了的，不數連續。不做「連續 N 天」這種斷了就歸零的成就
// - 拿到就不會被拿走：紙刪掉、行刪掉，成就還在；只有「清除所有資料」會清空
// - 第一次對成就（剛更新、剛裝好、舊資料已經夠格）只記下來，不跳提示，免得一打開跳一整排
// 「達成了哪些」全部從存檔算得出來，不另外記次數。這個檔只放資料與規則，不碰畫面。
// 2026-12-13 改成貼紙（照豆鍵的貼紙版成就）：每個成就一張貼紙圖，拿到時上面滑下一條、設定入口一個小紅點。

/// 一個成就
struct Achievement: Identifiable, Hashable {
    /// 存檔用的代號，定了就不要改；貼紙圖也用它（Assets.xcassets/Stickers/<id>）
    let id: String
    /// 解鎖後顯示的名字
    let title: String
    /// 怎麼拿到（沒解鎖也看得到，除非 hidden）
    let detail: String
    /// SF Symbol（iOS 16 就有的）：貼紙圖還沒放進來時先用它頂著
    let icon: String
    /// 成就頁分組的標題
    let group: String
    /// 驚喜型：解鎖前只顯示「？」
    var hidden = false

    /// 貼紙圖的名字（Stickers 資料夾有 provides-namespace，取圖要帶資料夾名）
    var sticker: String {
        "Stickers/\(id)"
    }
}

/// 一個 app 的成就本：記哪些解鎖了、什麼時候、哪些還沒點開看過，負責上面滑下來那一條。
/// 存在 UserDefaults：veggie.achievements.<app>（id → 解鎖時間）、.synced（對過第一次沒）、
/// .fresh（拿到了還沒點開看過的 id）、.dot（設定入口的小紅點）。
/// defaults 傳 nil 就只放在記憶體（測試、假資料模式）。只在主執行緒用
final class AchievementBook: ObservableObject {
    let app: String
    let all: [Achievement]
    /// 解鎖的 id → 解鎖時間
    @Published private(set) var unlocked: [String: Date] = [:]
    /// 上面滑下來那一條裡的貼紙；空的就是沒有那一條。一次拿到好幾張合成一條「拿到 3 張新貼紙」
    @Published private(set) var banner: [Achievement] = []
    /// 拿到了還沒點開看過的：格子上掛「新」，打開詳情時貼紙貼上來
    @Published private(set) var fresh: Set<String> = []
    /// 設定入口（紙的 ⋯、目錄的「設定」）的小紅點：拿到新的就亮，進設定看到成就卡就消
    @Published private(set) var dot = false
    /// 清過幾次：清之前排著、還沒算完的那一趟，回來時對不上就丟掉
    private(set) var epoch = 0
    private let defaults: UserDefaults?
    private var synced = false

    private var key: String {
        "veggie.achievements.\(app)"
    }

    private var syncedKey: String {
        "veggie.achievements.\(app).synced"
    }

    private var freshKey: String {
        "veggie.achievements.\(app).fresh"
    }

    private var dotKey: String {
        "veggie.achievements.\(app).dot"
    }

    init(app: String, all: [Achievement], defaults: UserDefaults?) {
        self.app = app
        self.all = all
        self.defaults = defaults
        guard let defaults else { return }
        synced = defaults.bool(forKey: syncedKey)
        // 外面進來的一律先驗：不是「字串 → 數字」的就當沒有
        if let raw = defaults.dictionary(forKey: key) {
            for (id, value) in raw {
                if let seconds = value as? Double {
                    unlocked[id] = Date(timeIntervalSince1970: seconds)
                }
            }
        }
        // 「新」只留真的拿到了的（存檔被改過、對不上的不算）
        fresh = Set(defaults.stringArray(forKey: freshKey) ?? []).filter { unlocked[$0] != nil }
        dot = defaults.bool(forKey: dotKey)
    }

    var count: Int {
        all.filter { unlocked[$0.id] != nil }.count
    }

    var total: Int {
        all.count
    }

    func isUnlocked(_ id: String) -> Bool {
        unlocked[id] != nil
    }

    func unlockedAt(_ id: String) -> Date? {
        unlocked[id]
    }

    func isFresh(_ id: String) -> Bool {
        fresh.contains(id)
    }

    /// 那一條現在放了哪幾張：又拿到新的就變，用來重新計時
    var bannerKey: String {
        banner.map(\.id).joined(separator: ",")
    }

    /// 分組，照 all 的順序
    var groups: [(title: String, items: [Achievement])] {
        var order: [String] = []
        var map: [String: [Achievement]] = [:]
        for item in all {
            if map[item.group] == nil {
                order.append(item.group)
            }
            map[item.group, default: []].append(item)
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    /// 設定頁成就卡那一排：拿到了的，還沒看過的排前面，其他新的在前；同一刻拿到的照 all 的順序
    var strip: [Achievement] {
        let got = all.enumerated().filter { unlocked[$0.element.id] != nil }
        return got.sorted { left, right in
            let newLeft = fresh.contains(left.element.id), newRight = fresh.contains(right.element.id)
            if newLeft != newRight {
                return newLeft
            }
            let dayLeft = unlocked[left.element.id] ?? .distantPast, dayRight = unlocked[right.element.id] ?? .distantPast
            if dayLeft != dayRight {
                return dayLeft > dayRight
            }
            return left.offset < right.offset
        }
        .map(\.element)
    }

    /// 把現在達成的丟進來：新解鎖的記下時間、掛上「新」、亮小紅點、放進上面那一條。
    /// 第一次同步（剛更新、剛裝好）只記不跳，免得舊使用者一打開跳一整排
    func sync(earned: Set<String>, now: Date = Date()) {
        let got = all.filter { earned.contains($0.id) && unlocked[$0.id] == nil }
        guard !got.isEmpty else {
            markSynced()
            return
        }
        for item in got {
            unlocked[item.id] = now
        }
        if synced {
            fresh.formUnion(got.map(\.id))
            dot = true
            banner += got.filter { !banner.contains($0) }
        }
        markSynced()
        persist()
    }

    /// 那一條收掉（點了、時間到）
    func dismissBanner() {
        guard !banner.isEmpty else { return }
        banner = []
    }

    /// 詳情頁打開了：這張不再算「新」
    func markSeen(_ id: String) {
        guard fresh.remove(id) != nil else { return }
        persist()
    }

    /// 進了設定、看到成就卡：入口的小紅點消掉（格子上的「新」要點開那張才消）
    func markDotSeen() {
        guard dot else { return }
        dot = false
        persist()
    }

    /// 清除所有資料時一起清。清完之後再拿到的照樣跳提示（不算第一次）
    func reset() {
        epoch += 1
        unlocked = [:]
        fresh = []
        dot = false
        banner = []
        persist()
    }

    private func markSynced() {
        guard !synced else { return }
        synced = true
        defaults?.set(true, forKey: syncedKey)
    }

    private func persist() {
        defaults?.set(unlocked.mapValues { $0.timeIntervalSince1970 }, forKey: key)
        defaults?.set(fresh.sorted(), forKey: freshKey)
        defaults?.set(dot, forKey: dotKey)
    }
}

/// 茄記的 16 個成就：都是免費版就拿得到的。教學紙原本那幾行不算「記下來」，劃掉照算
enum QiejiAchievements {
    static let all: [Achievement] = [
        // 記下來：所有紙加起來記了幾行（含最近刪除裡的）
        .init(id: "line1", title: "第一行", detail: "記下自己的第一行", icon: "pencil", group: "記下來"),
        .init(id: "line10", title: "十行", detail: "累積記下 10 行", icon: "pencil.line", group: "記下來"),
        .init(id: "line100", title: "一百行", detail: "累積記下 100 行", icon: "list.bullet", group: "記下來"),
        .init(id: "line500", title: "五百行", detail: "累積記下 500 行", icon: "books.vertical", group: "記下來"),
        .init(id: "line1000", title: "一千行", detail: "累積記下 1000 行", icon: "sparkles", group: "記下來"),
        .init(id: "long30", title: "長長一張", detail: "一張紙寫到 30 行", icon: "scroll", group: "記下來"),
        // 劃掉：想完的事往右滑
        .init(id: "strike1", title: "劃掉第一行", detail: "往右滑，劃掉一行", icon: "strikethrough", group: "劃掉"),
        .init(id: "strike30", title: "三十行", detail: "累積劃掉 30 行", icon: "scissors", group: "劃掉"),
        .init(id: "strike300", title: "三百行", detail: "累積劃掉 300 行", icon: "checkmark.seal", group: "劃掉"),
        .init(id: "clearAll", title: "整張劃完", detail: "一張清單 5 行以上全部劃掉", icon: "checkmark.circle.fill", group: "劃掉", hidden: true),
        // 紙：目錄裡的紙和資料夾
        .init(id: "note3", title: "三張紙", detail: "同時有 3 張紙", icon: "square.on.square", group: "紙"),
        .init(id: "note10", title: "十張紙", detail: "同時有 10 張紙", icon: "square.grid.2x2", group: "紙"),
        .init(id: "color", title: "換個顏色", detail: "把一張紙換成玉米黃以外的顏色", icon: "paintpalette", group: "紙"),
        .init(id: "glyph", title: "自己的字", detail: "改磚上的字", icon: "character", group: "紙"),
        .init(id: "pin", title: "釘起來", detail: "釘選一張紙", icon: "pin", group: "紙"),
        .init(id: "folder", title: "第一個資料夾", detail: "在目錄把兩張紙疊成資料夾", icon: "folder", group: "紙"),
    ]

    static let lineSteps = [("line1", 1), ("line10", 10), ("line100", 100), ("line500", 500), ("line1000", 1000)]
    /// 「長長一張」：一張紙最多寫到幾行（劃掉的也算）
    static let longSteps = [("long30", 30)]
    static let strikeSteps = [("strike1", 1), ("strike30", 30), ("strike300", 300)]
    static let noteSteps = [("note3", 3), ("note10", 10)]
    /// 「整張劃完」最少要幾行
    static let clearAllMin = 5

    private static let tutorialLines = Set(Tutorial.lines + Tutorial.linesBefore22)

    /// 從整份存檔數出來的量
    struct Tally: Equatable {
        var lines = 0 // 自己記的行（清單的行＋記事本每一行有字的）
        var longest = 0 // 最長那張紙有幾行（還在的紙；清單劃掉的也算，記事本數有字的行）
        var struck = 0 // 劃掉的行
        var notes = 0 // 現在有幾張紙（沒動過的教學紙不算）
        var clearAll = false
        var color = false
        var glyph = false
        var pin = false
        var folder = false
    }

    /// 自己記的一行：有字、不是教學紙原本的字
    private static func written(_ item: Item) -> Bool {
        !item.text.isEmpty && !tutorialLines.contains(item.text)
    }

    static func tally(_ book: Notebook) -> Tally {
        var out = Tally()
        for note in book.notes {
            // 最近刪除裡的紙、刪掉的行也算（寫過、劃過的都是做過的）
            for item in note.items + note.bin {
                if written(item) {
                    out.lines += 1
                }
                if item.done {
                    out.struck += 1
                }
            }
            let padLines = note.isText ? note.body.split(whereSeparator: \.isNewline).filter { !$0.allSatisfy(\.isWhitespace) }.count : 0
            out.lines += padLines
            guard !note.deleted else { continue }
            if !Tutorial.isUntouched(note) {
                out.notes += 1
            }
            // 一張紙寫到幾行：看紙上現在的行（刪掉的行不算這張的長度）
            out.longest = max(out.longest, note.isText ? padLines : note.items.filter(written).count)
            if !note.isText, note.items.count >= clearAllMin, note.items.allSatisfy(\.done) {
                out.clearAll = true
            }
            out.color = out.color || note.color != "yellow"
            out.glyph = out.glyph || !(note.glyph ?? "").isEmpty
            out.pin = out.pin || note.pinned
        }
        out.folder = !(book.folders ?? []).isEmpty
        return out
    }

    /// 現在已經達成的成就
    static func earned(_ book: Notebook) -> Set<String> {
        let got = Self.tally(book)
        var made = Set<String>()
        for (id, need) in lineSteps where got.lines >= need {
            made.insert(id)
        }
        for (id, need) in longSteps where got.longest >= need {
            made.insert(id)
        }
        for (id, need) in strikeSteps where got.struck >= need {
            made.insert(id)
        }
        for (id, need) in noteSteps where got.notes >= need {
            made.insert(id)
        }
        let flags = [
            ("clearAll", got.clearAll),
            ("color", got.color),
            ("glyph", got.glyph),
            ("pin", got.pin),
            ("folder", got.folder),
        ]
        for (id, on) in flags where on {
            made.insert(id)
        }
        return made
    }
}
