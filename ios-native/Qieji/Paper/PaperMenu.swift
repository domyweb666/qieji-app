import SwiftUI
import UIKit

/// ⋯ 選單有哪些項、怎麼分組（2.2 第 5 項重排，抽成資料好測）。由上到下：
/// 頂排三件（釘選、分享、複製全文）→ 顏色 › → 改名字、封面圖、上鎖 → 反轉、全部恢復、清掉劃掉的 →
/// 「所有清單都會換」字的大小 ›、紙張材質 › → 設定 → 刪除這張。一樣都沒砍，條件照 2.1
enum PaperMenuPlan {
    enum Item: Hashable {
        case pin, share, copyAll
        case color
        case rename, cover, coverRemove, lock
        case reverse, unstrikeAll, clearDone
        case textSize, texture
        case settings, delete
    }

    /// 一組：頂排（並排的圖示＋小字）、一般的組（組跟組之間系統畫粗縫）、有組名的組
    struct Part: Equatable {
        var title: String?
        var items: [Item]
        var row = false
    }

    /// full＝買了完整版；lockedNow＝上鎖、還沒驗過（拿得到內容的項目都不列）
    static func parts(_ note: Note, full: Bool, lockedNow: Bool) -> [Part] {
        // 釘選、分享、複製全文都免費；上鎖還沒驗過只剩釘選
        let top: [Item] = lockedNow ? [.pin] : [.pin, .share, .copyAll]
        // 完整版功能沒買就不列（2026-11-14 多米：列出來點了才說要買，看了煩）；已經放好的封面、上了的鎖照樣拿得掉
        var paper: [Item] = [.rename]
        if full, !lockedNow {
            paper.append(.cover)
        }
        if note.cover != nil, !lockedNow {
            paper.append(.coverRemove)
        }
        if note.locked || full {
            paper.append(.lock)
        }
        // 整理那組只有清單有；記事本沒有行可以反轉、劃掉
        var tidy: [Item] = []
        if !note.isText, !lockedNow {
            if note.items.count >= 2 {
                tidy.append(.reverse)
            }
            if note.items.contains(where: \.done) {
                tidy += [.unstrikeAll, .clearDone]
            }
        }
        // 字級是完整版功能，沒買不列（同設定頁以前的規矩）
        let looks: [Item] = full ? [.textSize, .texture] : [.texture]
        let parts = [
            Part(items: top, row: true),
            Part(items: [.color]),
            Part(items: paper),
            Part(items: tidy),
            Part(title: Words.allListsChange, items: looks),
            Part(items: [.settings]),
            Part(items: [.delete]),
        ]
        return parts.filter { !$0.items.isEmpty }
    }
}

/// ⋯ 選單（2.2 第 5 項照 iOS 26 備忘錄的排法）：分組與條件在 PaperMenuPlan，這裡只管每一項長什麼樣、按了做什麼。
/// 圖示的墨色在 PaperHeader 的 Menu 上用 tint 設（不跟全 app 的茄紫）
struct PaperMenu: View {
    @ObservedObject var store: Store
    let note: Note
    let onRoute: (Route) -> Void
    let onRename: () -> Void
    let onPinFull: ([Note]) -> Void
    var onCover: () -> Void = {}
    var onLock: () -> Void = {}
    var onDelete: () -> Void = {}
    var lockedNow = false
    @ObservedObject private var size = TextSize.shared
    @ObservedObject private var texture = PaperTexture.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let parts = PaperMenuPlan.parts(note, full: store.isFull, lockedNow: lockedNow)
        ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
            group(part)
        }
    }

    @ViewBuilder private func group(_ part: PaperMenuPlan.Part) -> some View {
        if part.row {
            // 預設樣式在選單裡就是一排「圖示＋小字」（UIMenu 的 medium）；.compactMenu 放在選單裡會變成子選單，不用
            ControlGroup { rows(part.items) }
        } else if let title = part.title {
            Section(title) { rows(part.items) }
        } else {
            Section { rows(part.items) }
        }
    }

    private func rows(_ items: [PaperMenuPlan.Item]) -> some View {
        ForEach(items, id: \.self) { row($0) }
    }

    @ViewBuilder private func row(_ item: PaperMenuPlan.Item) -> some View {
        switch item {
        case .pin:
            Button {
                if let pins = store.pinOrAsk(note.id) {
                    onPinFull(pins)
                }
            } label: {
                Label(note.pinned ? Words.unpin : Words.pin, systemImage: note.pinned ? "pin.slash" : "pin")
            }
        case .share:
            ShareLink(item: shareText) { Label(Words.share, systemImage: "square.and.arrow.up") }
        case .copyAll:
            Button {
                UIPasteboard.general.string = shareText
                store.toast = Store.Toast(text: Words.copied)
            } label: { Label(Words.copyAll, systemImage: "doc.on.doc") }
        case .color:
            colors
        case .rename:
            Button(action: onRename) { Label(Words.rename, systemImage: "pencil") }
        case .cover:
            Button(action: onCover) {
                Label(note.cover == nil ? Words.coverPut : Words.coverSwap, systemImage: "photo")
            }
        case .coverRemove:
            Button { store.clearCover(note.id) } label: { Label(Words.coverRemove, systemImage: "rectangle.slash") }
        case .lock:
            Button(action: onLock) {
                Label(note.locked ? Words.lockOff : Words.lockOn, systemImage: note.locked ? "lock.open" : "lock")
            }
        case .reverse:
            Button { store.reverseLines(note.id) } label: { Label(Words.reverse, systemImage: "arrow.up.arrow.down") }
        case .unstrikeAll:
            Button { store.unstrikeAll(note.id) } label: { Label(Words.unstrikeAll, systemImage: "arrow.uturn.backward") }
        case .clearDone:
            Button { store.clearDone(note.id) } label: { Label(Words.clearDone, systemImage: "eraser") }
        case .textSize:
            sizes
        case .texture:
            textures
        case .settings:
            Button { onRoute(.settings) } label: { Label(Words.settings, systemImage: "gearshape") }
        case .delete:
            Button(role: .destructive, action: onDelete) { Label(Words.deleteNote, systemImage: "trash") }
        }
    }

    /// 顏色（2.2 第 5 項，取代原本最上面那排九色點）：一列「顏色　紅蘿蔔」配這張紙的色點；
    /// 子選單九種照順序寫蔬菜名、左邊原色圓、目前那色打勾。選了不關、紙當場換色、震一下（跟字的大小、紙張材質同一套）
    private var colors: some View {
        let current = store.book.note(note.id)?.color ?? note.color // 看現在的資料：選單開著換色，打勾要跟著走
        return Menu {
            ForEach(NoteColor.keys, id: \.self) { key in
                Toggle(isOn: pick(current == key) { store.setColor(note.id, key) }) {
                    Label { Text(ColorName.name(key)) } icon: { dot(key) }
                }
                .accessibilityLabel(ColorName.voice(key))
            }
        } label: {
            Label { Text(Words.colorTitle) } icon: { dot(current) }
            Text(ColorName.name(current))
        }
        .menuActionDismissBehavior(.disabled)
    }

    /// 色點用畫好的原色圖：系統選單會把一般圖示染成同一個顏色
    private func dot(_ key: String) -> some View {
        Image(uiImage: ColorDot.image(key, dark: scheme == .dark)).renderingMode(.original)
    }

    /// 字的大小、紙張材質（2026-11-27 從設定頁搬來，多米：一調就看得到，放設定要一直切換畫面）。
    /// 子選單選了不關，紙就在旁邊跟著換，可以連點比較；字級是完整版功能，沒買不列（PaperMenuPlan 管）
    private var sizes: some View {
        Menu {
            ForEach(TextSize.choices, id: \.scale) { choice in
                Toggle(choice.label, isOn: pick(size.scale == choice.scale) { size.set(choice.scale) })
            }
        } label: {
            Label(Words.textSize, systemImage: "textformat.size")
            Text(TextSize.label(size.scale))
        }
        .menuActionDismissBehavior(.disabled)
    }

    private var textures: some View {
        Menu {
            ForEach(PaperTexture.choices, id: \.key) { choice in
                Toggle(choice.label, isOn: pick(texture.key == choice.key) { texture.set(choice.key) })
            }
        } label: {
            Label(Words.paperTexture, systemImage: "rectangle.pattern.checkered")
            Text(PaperTexture.label(texture.key))
        }
        .menuActionDismissBehavior(.disabled)
    }

    /// 子選單的打勾：點沒勾的就換過去、震一下；點已經勾的不動
    private func pick(_ on: Bool, _ set: @escaping () -> Void) -> Binding<Bool> {
        Binding(get: { on }, set: { value in
            guard value, !on else { return }
            set()
            Haptic.tick()
        })
    }

    /// 分享、複製全文：名字空一行，再來每行編號
    private var shareText: String {
        let note = store.book.note(note.id) ?? note // 打到一半的字也要在（打字不會每個字都重畫這裡）
        return (note.title.isEmpty ? "" : note.title + "\n\n") + PerfMeter.time("plain") { Labels.plain(note) }
    }
}

/// 顏色的名字。voice 給 VoiceOver：「紫色（茄子）」，跟 1.1 Swatches 一樣；name 印在畫面上：蔬菜名（2.2 第 5 項）
enum ColorName {
    static func voice(_ key: String) -> String {
        NoteColor.names[key].map { "\($0.hue)（\($0.name)）" } ?? key
    }

    /// 不認得的 key 當玉米，跟 Tok.note 畫出來的顏色對得上
    static func name(_ key: String) -> String {
        (NoteColor.names[key] ?? NoteColor.names["yellow"])?.name ?? ""
    }
}

/// 選單裡的小色點：先畫成圖、標成原色，系統才不會把它染成跟其他圖示同一色。外面一圈細框，白蘿蔔在玻璃上才看得出邊
enum ColorDot {
    static func image(_ key: String, dark: Bool) -> UIImage {
        let side = Tok.Shape.menuDot, line = Tok.Shape.borderCard
        let traits = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        let fill = UIColor(Tok.note(key).dot).resolvedColor(with: traits)
        let edge = UIColor(Tok.Col.dotOutline).resolvedColor(with: traits)
        let drawn = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { _ in
            let ring = UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: side, height: side).insetBy(dx: line / 2, dy: line / 2))
            fill.setFill()
            ring.fill()
            ring.lineWidth = line
            edge.setStroke()
            ring.stroke()
        }
        return drawn.withRenderingMode(.alwaysOriginal)
    }
}
