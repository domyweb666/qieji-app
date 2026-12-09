import SwiftUI
import UIKit

/// 目錄的搜尋：直接列出符合的那幾行，上面標是哪一張（結果的樣子在 SearchResults）。點一行或清單名＝打開那張
struct DirSearchList: View {
    @ObservedObject var store: Store
    @ObservedObject var model: DirModel

    var body: some View {
        ScrollView {
            SearchResults(
                hits: model.searchHits(),
                needle: Labels.trim(model.query),
                openNote: { model.pick($0) },
                openLine: { model.pick($0, line: $1) }
            )
            .padding(.top, Tok.Space.sm)
            .padding(.bottom, Tok.Space.lg)
        }
        .scrollDismissesKeyboard(.immediately)
    }
}

/// 搬行模式的搜尋：找要搬到哪一張，照舊列磚，所有頁的紙一起找、上下捲，不分頁、不能拖
struct DirPickGrid: View {
    @ObservedObject var store: Store
    @ObservedObject var model: DirModel

    var body: some View {
        let notes = Seats.seatedNotes(store.book, query: model.query)
        let columns = Array(repeating: GridItem(.fixed(model.cellWidth), spacing: Tok.Space.zero), count: DirMetrics.cols)
        ScrollView {
            LazyVGrid(columns: columns, spacing: Tok.Shape.tileRowGap) {
                ForEach(notes) { note in
                    let block = model.moveBlock(note)
                    Button { model.pick(note.id) } label: {
                        DirTileFace(
                            entry: Seats.Entry(id: note.id, note: note, notes: [note]),
                            cell: model.cellWidth, current: note.id == store.currentID, blocked: block
                        )
                    }
                    .disabled(block != nil)
                    .accessibilityLabel(block.map { Words.moveBlockedVoice(Labels.label(note), $0.label) } ?? Labels.label(note))
                }
            }
            .padding(.top, Tok.Space.sm + Tok.Space.md)
            if notes.isEmpty {
                EmptyNote(lines: [Words.searchNoneNote(Labels.trim(model.query))])
            }
        }
        .scrollDismissesKeyboard(.immediately)
    }
}
