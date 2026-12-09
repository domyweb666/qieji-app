import SwiftUI
import UIKit

/// 浮層後面那一層：霧面（毛玻璃）再疊一層很淡的暗；開了「減少透明度」改用實的暗幕
struct Veil: View {
    let solidColor: Color
    /// 霧幾成（沒給＝系統最薄的那種材質，整片蓋住）
    var soft: CGFloat?
    @Environment(\.accessibilityReduceTransparency) private var solid

    var body: some View {
        ZStack {
            if !solid {
                if let soft {
                    SoftBlur(amount: soft)
                } else {
                    Rectangle().fill(.ultraThinMaterial)
                }
            }
            solid ? solidColor : Tok.Col.folderVeilBlur
        }
    }
}

/// 空白畫面：置中的灰色說明，一行講現況、一行講怎麼辦（照 Expo 版 Empty；插圖 2026-11-01 拿掉）
struct EmptyNote: View {
    let lines: [String]

    var body: some View {
        VStack(spacing: Tok.Space.xs) {
            ForEach(lines, id: \.self) { line in
                Text(line)
                    .font(Tok.Font.callout)
                    .foregroundColor(Tok.Col.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Tok.Space.xxl)
        .padding(.horizontal, Tok.Space.gutter)
        .accessibilityElement(children: .combine)
    }
}

extension Store {
    /// 開新的一張（玉米黃）放進目錄指定的位置；不換紙、不開輸入框。回傳新紙的 id
    func makeNote(hole: String?, after: String?) -> String {
        let now = Clock.now()
        let note = Note.blank(color: "yellow", now: now)
        edit { book in
            book.notes.append(note)
            if hole != nil || after != nil {
                Seats.seatNew(&book, noteID: note.id, now: now, hole: hole, after: after)
            }
        }
        return note.id
    }

    /// 把現在這張紙的一行搬到另一張的最上面。那張滿了回 false（提示已經跳了）；其他情況回 true。
    /// 記事本放不了行（搬過去會看不見，P4 多米 12/09 選 B）：不搬。
    /// 搬完的提示條寫去哪張、可以復原（2.2 第 4 項）：復原把那行搬回原本那張的原位
    func moveLine(_ itemID: String, to target: String) -> Bool {
        guard let from = current, from.id != target, let dest = book.note(target), !dest.isText,
              let at = from.items.firstIndex(where: { $0.id == itemID }) else { return true }
        guard Lines.room(dest) > 0 else {
            toast = Toast(text: Words.full(Lines.max))
            return false
        }
        let now = Clock.now()
        let fromID = from.id, item = from.items[at]
        edit { book in
            guard let source = book.index(fromID), let goal = book.index(target) else { return }
            book.notes[source].items.removeAll { $0.id == itemID }
            book.notes[source].updated = now
            book.notes[goal].items.insert(item, at: 0)
            book.notes[goal].updated = now
        }
        toast = .moved(to: dest) { [weak self] in self?.moveBack(itemID, from: target, to: fromID, at: at) }
        return true
    }

    /// 復原搬行：從搬去的那張拿回來，放回原本那張的第 at 行。
    /// 這幾秒內那行在那張被刪了、原本那張被刪了：不動；原本那張滿了：講一聲，行留在搬去的那張
    func moveBack(_ itemID: String, from target: String, to source: String, at: Int) {
        guard let dest = book.note(target), let item = dest.items.first(where: { $0.id == itemID }),
              let home = book.note(source), !home.deleted else { return }
        guard Lines.room(home) > 0 else {
            // 按「復原」之後提示條會被清掉：晚一格才跳，不然馬上被蓋掉
            DispatchQueue.main.async { [weak self] in self?.toast = Toast(text: Words.full(Lines.max)) }
            return
        }
        let now = Clock.now()
        edit { book in
            guard let goal = book.index(target), let back = book.index(source) else { return }
            book.notes[goal].items.removeAll { $0.id == itemID }
            book.notes[goal].updated = now
            book.notes[back].items.insert(item, at: min(at, book.notes[back].items.count))
            book.notes[back].updated = now
        }
    }
}
