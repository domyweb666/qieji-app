import SwiftUI

/// 搬行模式裡搬不進去的紙（2.2 第 4 項）：留在原位變淡（40%）、磚下換成為什麼，點了沒反應
enum MoveBlock: Equatable {
    case here // 那一行就在這張
    case pad // 記事本放不了行（P4，多米 12/09 選 B：留原位變灰，不拿掉）

    static func of(_ note: Note, current: String?) -> MoveBlock? {
        if note.id == current {
            return .here
        }
        return note.isText ? .pad : nil
    }

    /// 磚下的字（VoiceOver 也唸這句，再加「不能搬」）
    var label: String {
        switch self {
        case .here: Words.moveHere
        case .pad: Words.movePadNo
        }
    }
}

extension DirModel {
    /// 這張在搬行模式裡搬不搬得進去；不是搬行模式一律 nil
    func moveBlock(_ note: Note) -> MoveBlock? {
        guard movingItem != nil else { return nil }
        return MoveBlock.of(note, current: store.currentID)
    }

    func moveBlock(id: String) -> MoveBlock? {
        store.book.note(id).flatMap { moveBlock($0) }
    }

    /// 搬進那張。紙上那一行往右下滑出、不變紅，跟左滑刪除分開（LineList 的 departing）。那張滿了回 false
    func moveAway(_ line: String, to id: String) -> Bool {
        let list = LineListView.current
        list?.departing = line
        let moved = store.moveLine(line, to: id)
        if !moved {
            list?.departing = nil
        }
        return moved
    }
}

/// 搬行模式的頂排（2.2 第 4 項，原型 Move.dc.html）：左上 ✕ 取消（回紙、那行不動）、
/// 中間「搬到哪一張？」和那一行的開頭、右上「＋ 新的一張」。下面接原本的搜尋框
struct DirMoveBar: View {
    @ObservedObject var model: DirModel
    let item: Item

    var body: some View {
        HStack(spacing: Tok.Space.md) {
            Button { model.close() } label: {
                Image(systemName: "xmark")
                    .font(Tok.Font.barIcon)
                    .foregroundColor(Tok.Col.textPrimary)
                    .frame(width: Tok.Shape.hitMin, height: Tok.Shape.hitMin)
                    .frost(Circle(), interactive: true)
            }
            .buttonStyle(FrostPress())
            .accessibilityLabel(Words.moveCancel)
            .bigPeek(Words.moveCancel, symbol: "xmark")
            VStack(spacing: Tok.Space.xxs) {
                Text(Words.moveAsk)
                    .font(Tok.Font.headline)
                    .foregroundColor(Tok.Col.textPrimary)
                Text(Words.moveLine(ToastText.head(item.text, ToastText.headLong)))
                    .font(Tok.Font.footnote)
                    .foregroundColor(Tok.Col.textSecondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Button { model.add() } label: {
                HStack(spacing: Tok.Shape.moveNewGap) {
                    Image(systemName: "plus")
                    Text(Words.newNote)
                }
                .font(Tok.Font.calloutStrong)
                .foregroundColor(Tok.Col.textPrimary)
                .padding(.horizontal, Tok.Space.lg)
                .frame(minHeight: Tok.Shape.hitMin)
                .frost(Capsule(), interactive: true)
            }
            .buttonStyle(FrostPress())
            .accessibilityLabel(Words.moveToNew)
        }
        .padding(.horizontal, Tok.Space.gutter)
        .padding(.bottom, Tok.Space.sm)
    }
}
