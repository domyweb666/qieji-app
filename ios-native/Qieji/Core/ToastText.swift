import Foundation

/// 提示條上的字（2.2 第 4 項）：寫出刪了哪一行、搬去哪張。放不下就一步步縮，最後退成「「買牛…」已刪除」。
/// 純計算，測試在 QiejiTests/FeedbackTests.swift
enum ToastText {
    static let headLong = 8 // 行字最多留幾個字，多的加「…」
    static let headMid = 5
    static let headShort = 3

    /// 前 count 個字，多的加「…」。換行換成空白、頭尾空白拿掉
    static func head(_ text: String, _ count: Int) -> String {
        let clean = oneLine(text)
        guard clean.count > count else { return clean }
        return String(clean.prefix(count)) + "…"
    }

    /// 同一段給 VoiceOver 唸的：不唸「…」
    static func spokenHead(_ text: String, _ count: Int = headLong) -> String {
        String(oneLine(text).prefix(count))
    }

    /// 刪掉的東西（一行的字、一張的名字）：由長到短，畫的時候挑第一句放得下的。
    /// 先拿掉「移到最近刪除」換成「已刪除」，再把字截短
    static func binned(_ what: String) -> [String] {
        unique([
            Words.binnedTo(what),
            Words.binnedShort(what),
            Words.binnedShort(head(what, headMid)),
            Words.binnedShort(head(what, headShort)),
        ])
    }

    /// 刪一行：行字先截前 8 個字
    static func binnedLine(_ text: String) -> [String] {
        binned(head(text, headLong))
    }

    private static func oneLine(_ text: String) -> String {
        Labels.trim(text.replacingOccurrences(of: "\n", with: " "))
    }

    /// 字太短的話幾句會一樣：留第一次出現的
    private static func unique(_ list: [String]) -> [String] {
        var seen: Set<String> = []
        return list.filter { seen.insert($0).inserted }
    }
}

extension Store.Toast {
    /// 刪一行：「「買牛奶跟雞蛋各一…」移到最近刪除｜復原」，小方磚是那張紙的磚色
    static func binned(line: String, tint: String, undo: @escaping () -> Void) -> Store.Toast {
        let fits = ToastText.binnedLine(line)
        return Store.Toast(
            text: fits[0], tighter: Array(fits.dropFirst()), tint: tint,
            spoken: Words.binnedTo(ToastText.spokenHead(line)), undo: undo
        )
    }

    /// 刪一整張：名字照選單的寫法（沒取名的「未命名・第一行開頭」，上鎖的不露字）
    static func binned(note: Note, undo: @escaping () -> Void) -> Store.Toast {
        let fits = ToastText.binned(Labels.pickLabel(note))
        return Store.Toast(
            text: fits[0], tighter: Array(fits.dropFirst()), tint: note.color,
            spoken: Words.binnedTo(Labels.pick(note).spoken), undo: undo
        )
    }

    /// 搬一行：「搬到〈買菜〉｜復原」，小方磚是目的地的磚色
    static func moved(to note: Note, undo: @escaping () -> Void) -> Store.Toast {
        Store.Toast(
            text: Words.movedTo(Labels.pickLabel(note)), tint: note.color,
            spoken: Words.movedTo(Labels.pick(note).spoken), undo: undo
        )
    }
}

/// 提示條停多久（2.2 第 4 項）：不帶復原的照舊 3.5 秒；帶復原的 5 秒，手指按在上面時不算；
/// VoiceOver 開著時帶復原的不自己收，等焦點離開。時間用開機後的秒數（ProcessInfo.systemUptime）
struct ToastClock: Equatable {
    let total: Double
    private(set) var used: Double = 0
    private(set) var since: Double? // 這一段從什麼時候開始算；nil＝停著

    init(undo: Bool, at now: Double) {
        total = undo ? Tok.Timing.toastUndoStay : Tok.Timing.toastStay
        since = now
    }

    /// 不自己收、等 VoiceOver 焦點離開
    static func waits(undo: Bool, voiceOver: Bool) -> Bool {
        undo && voiceOver
    }

    var held: Bool {
        since == nil
    }

    /// 手指按下：停表
    mutating func hold(at now: Double) {
        guard let since else { return }
        used += max(0, now - since)
        self.since = nil
    }

    /// 手指放開：接著算（按著的那段不算）
    mutating func release(at now: Double) {
        if since == nil {
            since = now
        }
    }

    /// 還要停多久
    func left(at now: Double) -> Double {
        let running = since.map { max(0, now - $0) } ?? 0
        return max(0, total - used - running)
    }
}
