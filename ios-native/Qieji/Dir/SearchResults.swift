import SwiftUI

/// 搜尋結果怎麼排、每組列幾行（2.2 第 3 項，多米 12/09 定入口 A）。只管資料，畫面在 SearchResults
enum SearchShelf {
    /// 每組先列幾行，多的收在「再看 N 行」
    static let firstRows = 3

    /// 名字符合的那幾組排最前面，其他照原本順序（目錄的座位）；兩邊各自不換先後
    static func order(_ hits: [Seats.LineHit]) -> [Seats.LineHit] {
        hits.filter(\.title) + hits.filter { !$0.title }
    }

    /// 這組現在列哪幾行：收著只列前 3 行，展開全列
    static func shown(_ hit: Seats.LineHit, open: Bool) -> [Item] {
        open ? hit.lines : Array(hit.lines.prefix(firstRows))
    }

    /// 收著時藏了幾行（「再看 N 行」的 N）
    static func hidden(_ hit: Seats.LineHit) -> Int {
        max(0, hit.lines.count - firstRows)
    }

    /// 全部一共幾行
    static func lineCount(_ hits: [Seats.LineHit]) -> Int {
        hits.reduce(0) { $0 + $1.lines.count }
    }
}

/// 搜尋結果：頂端一行「找到幾行，在幾張清單」；每張一組，組頭小方磚＋名字＋右邊灰字幾行；每組先列 3 行，多的收在組尾「再看 N 行」。
/// 只吃結果和兩個動作，不認得目錄：之後別的入口要放搜尋，直接拿這個用。排序在外面先排好（SearchShelf.order）
struct SearchResults: View {
    let hits: [Seats.LineHit]
    let needle: String // 去掉頭尾空白的搜尋字
    let openNote: (String) -> Void
    let openLine: (_ note: String, _ line: String) -> Void
    @State private var opened: Set<String> = [] // 展開的那幾組
    @Environment(\.displayScale) private var scale

    var body: some View {
        LazyVStack(alignment: .leading, spacing: Tok.Space.zero) {
            if hits.isEmpty {
                nothing
            } else {
                Text(Words.searchFound(lines: SearchShelf.lineCount(hits), notes: hits.count))
                    .font(Tok.Font.footnote)
                    .foregroundColor(Tok.Col.textSecondary)
                    .padding(.horizontal, Tok.Space.gutter)
                ForEach(hits, id: \.note.id) { hit in
                    group(hit)
                }
            }
        }
        // 換了字就全部收回 3 行
        .onChange(of: needle) { _ in opened = [] }
    }

    private func group(_ hit: Seats.LineHit) -> some View {
        let open = opened.contains(hit.note.id)
        let pick = Labels.pick(hit.note)
        let rows = SearchShelf.shown(hit, open: open)
        let more = SearchShelf.hidden(hit)
        return VStack(alignment: .leading, spacing: Tok.Space.zero) {
            Button { openNote(hit.note.id) } label: { head(hit, pick) }
                .buttonStyle(PressDim())
                .accessibilityLabel(Words.openNoteVoice(pick.spoken))
                .accessibilityValue(Words.hitCount(lines: hit.lines.count, title: hit.title))
            ForEach(Array(rows.enumerated()), id: \.offset) { index, line in
                if index > 0 {
                    Tok.Col.separator
                        .frame(height: 1 / scale)
                        .padding(.leading, Tok.Space.gutter)
                        .accessibilityHidden(true)
                }
                Button { openLine(hit.note.id, line.id) } label: { row(line) }
                    .buttonStyle(SearchPress())
                    .padding(.horizontal, Tok.Space.sm)
                    .accessibilityLabel(Words.searchHitVoice(line.text, pick.spoken))
            }
            if more > 0 {
                moreRow(hit.note.id, voice: pick.spoken, count: more, open: open)
            }
        }
        .padding(.top, Tok.Space.sm)
    }

    /// 組頭：左邊 22 點小方磚（跟清單名膠囊裡那塊同一個）＋名字；右邊灰字「3 行」「名字符合・5 行」
    private func head(_ hit: Seats.LineHit, _ pick: Labels.Pick) -> some View {
        HStack(spacing: Tok.Space.sm) {
            NoteTile(note: hit.note, side: Tok.Shape.titleIcon)
            name(pick, hit.title ? needle : "")
                .font(Tok.Font.callout.weight(.semibold))
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: Tok.Space.sm)
            Text(Words.hitCount(lines: hit.lines.count, title: hit.title))
                .font(Tok.Font.footnote)
                .foregroundColor(Tok.Col.textSecondary)
                .lineLimit(1)
                .layoutPriority(1)
        }
        .padding(.horizontal, Tok.Space.gutter)
        .frame(minHeight: Tok.Shape.hitMin)
        .contentShape(Rectangle())
    }

    /// 名字照 Labels.pick 的兩色畫法（「未命名・」淡、第一行開頭深）；名字打中的字一樣茄紫粗體；上鎖的後面跟淡的鎖頭
    private func name(_ pick: Labels.Pick, _ mark: String) -> Text {
        let lead = pick.untitled
            ? Text(pick.lead).foregroundColor(Tok.Col.textSecondary)
            : SearchResults.marked(pick.lead, mark).foregroundColor(Tok.Col.textPrimary)
        let named = lead + Text(pick.rest).foregroundColor(Tok.Col.textPrimary)
        guard pick.locked else { return named }
        return named + Text(verbatim: " ")
            + Text(Image(systemName: "lock.fill")).font(Tok.Font.footnote).foregroundColor(Tok.Col.textSecondary)
    }

    private func row(_ line: Item) -> some View {
        SearchResults.marked(line.text, needle)
            .font(Tok.Font.body)
            .foregroundColor(line.done ? Tok.Col.textStrike : Tok.Col.textPrimary)
            .strikethrough(line.done)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .padding(.vertical, Tok.Space.md)
            .frame(maxWidth: .infinity, minHeight: Tok.Shape.hitMin, alignment: .leading)
            .padding(.horizontal, Tok.Space.md)
            .contentShape(Rectangle())
    }

    /// 組尾一列淡字「再看 2 行 ▾」，點了全展開、變「收起 ▴」。VoiceOver 唸「讀書筆記，再看 2 行」
    private func moreRow(_ id: String, voice: String, count: Int, open: Bool) -> some View {
        Button {
            if open {
                opened.remove(id)
            } else {
                opened.insert(id)
            }
        } label: {
            HStack(spacing: Tok.Space.xs) {
                Text(open ? Words.foldLines : Words.moreLines(count))
                Image(systemName: open ? "chevron.up" : "chevron.down")
                    .font(Tok.Font.chevron)
                    .accessibilityHidden(true)
            }
            .font(Tok.Font.callout)
            .foregroundColor(Tok.Col.textMuted)
            .padding(.horizontal, Tok.Space.gutter)
            .frame(maxWidth: .infinity, minHeight: Tok.Shape.hitMin, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressDim())
        .accessibilityLabel(open ? Words.foldVoice(voice) : Words.moreVoice(voice, count))
    }

    /// 沒結果：「找不到「發票」」，下面一行灰字給下一步。不放圖
    private var nothing: some View {
        VStack(spacing: Tok.Space.xs) {
            Text(Words.searchNone(needle))
                .font(Tok.Font.headline)
                .foregroundColor(Tok.Col.textPrimary)
            Text(Words.searchNoneTip)
                .font(Tok.Font.callout)
                .foregroundColor(Tok.Col.textSecondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, Tok.Space.xxl)
        .padding(.horizontal, Tok.Space.gutter)
        .accessibilityElement(children: .combine)
    }

    /// 按住一行：底色變淡紫（1.1 搜尋結果的 pressed）
    private struct SearchPress: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.background(
                RoundedRectangle(cornerRadius: Tok.Shape.radiusMd, style: .continuous)
                    .fill(configuration.isPressed ? Tok.Col.pressedFill : Color.clear)
            )
        }
    }

    /// 打中的字用茄紫粗體；行很長、打中的字在後面時，從它前面幾個字開始顯示（前面補 …）
    static func marked(_ text: String, _ needle: String) -> Text {
        let flat = text.replacingOccurrences(of: "\n", with: " ")
        guard !needle.isEmpty, let range = flat.range(of: needle, options: .caseInsensitive) else { return Text(flat) }
        let lead = 12
        let before = flat[..<range.lowerBound]
        let head = before.count > lead ? "…" + String(before.suffix(lead)) : String(before)
        return Text(head) + Text(String(flat[range])).foregroundColor(Tok.Col.accent).fontWeight(.semibold)
            + Text(String(flat[range.upperBound...]))
    }
}
