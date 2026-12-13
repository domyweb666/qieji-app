import SwiftUI
import UIKit

/// 目錄面板掛在紙的上面。只有這一層看著目錄的狀態，紙不會跟著目錄每一格重畫；根畫面重畫時這裡也不跟著重做。
/// 打開 app 之後趁閒著分幾次做好、藏在螢幕外面，之後打開只要滑上來（第一次掛上去系統要查一大堆型別，一次做完會卡 100 多毫秒）
struct DirHost: View, Equatable {
    let store: Store
    @ObservedObject var model: DirModel
    let onRoute: (Route) -> Void

    static func == (lhs: DirHost, rhs: DirHost) -> Bool {
        lhs.model === rhs.model
    }

    var body: some View {
        if model.stage > 0 {
            ZStack {
                DirPanel(store: store, model: model, onRoute: onRoute)
                // 改磚上的字：自己畫的卡片，放在釘住螢幕的那層外面，才會停在鍵盤上方那段的正中
                if let id = model.glyphFor, let note = store.book.note(id) {
                    DirGlyphCard(note: note) { store.setGlyph(id, $0) } close: { model.glyphFor = nil }
                        .transition(.opacity)
                }
            }
            .animation(Tok.Motion.fade, value: model.glyphFor)
            .opacity(model.shown ? 1 : 0)
            .allowsHitTesting(model.shown)
            .accessibilityHidden(!model.shown)
        }
    }
}

/// 目錄面板（清單總覽）：自己做的面板，從螢幕下面升上來，上面留一截看得到後面的紙。
/// 開：切換清單的「管理所有清單」、行的「搬到…」。收：點上面露出的那截紙、把頂端把手往下拉、點一塊磚。
/// 裡面：搜尋、新的一張、方磚（一排四塊、放不下往右一頁）、資料夾、最近刪除、設定。
/// 整層蓋滿螢幕（不避開瀏海和底部），所以裡面量到的位置就是螢幕座標，拖曳不用換算。
struct DirPanel: View {
    let store: Store // 資料變了由 model 叫重畫（收著的時候不用）
    @ObservedObject var model: DirModel
    let onRoute: (Route) -> Void
    @FocusState private var searchFocused: Bool
    @Environment(\.displayScale) private var scale

    static let space = "dirPanel"

    var body: some View {
        pinned
            .ignoresSafeArea()
            .allowsHitTesting(model.isOpen)
            .onChange(of: model.query) { _ in searchChanged() }
            // 打開、收起都從鍵盤收著開始：從搜尋結果點進紙、再開目錄時，鍵盤不自己升起
            .onChange(of: model.shown) { _ in searchFocused = false }
            // 提示條在目錄裡浮在頁點上方（2.2 第 4 項）：開、收、格子區變了就講一聲
            .onChange(of: model.isOpen) { _ in tellToast() }
            .onChange(of: model.gridFrame) { _ in tellToast() }
            .onChange(of: searchFocused) { focused in
                guard focused, model.searchBox.selectOnFocus else { return }
                model.searchBox.selectOnFocus = false
                // 帶回來的字全選，一打字就換掉。等這一輪點下去放好游標之後再選，不然會被游標蓋掉
                DispatchQueue.main.async {
                    UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil)
                }
            }
            .alert(deleteTitle, isPresented: flag(\.askDelete)) {
                Button(Words.delete, role: .destructive) {
                    if let id = model.askDelete {
                        model.delete(id)
                    }
                }
                Button(Words.cancel, role: .cancel) {}
            }
            .confirmationDialog(Words.putIn, isPresented: flag(\.putInFor), titleVisibility: .visible) { folderChoices }
            // 釘滿 5 張再釘：一步問要換掉哪一張（1.1 pin.ts），換完提示條可以復原
            .confirmationDialog(Words.pinFullTitle(Seats.pinMax), isPresented: flag(\.pinSwapFor), titleVisibility: .visible) {
                if let id = model.pinSwapFor {
                    ForEach(Seats.pinned(store.book)) { other in
                        Button(Labels.pickLabel(other)) { store.swapPin(id, out: other.id) }
                    }
                }
                Button(Words.cancel, role: .cancel) {}
            } message: {
                Text(Words.pinSwapAsk)
            }
    }

    /// 整層釘在螢幕最上面：量自己現在被放在螢幕的多高，再扣回去。
    /// 鍵盤升起時外面那層會變矮、被往上推，目錄不能跟著動（搜尋列會跑到狀態列底下）。
    /// 左右不扣：推進設定、最近刪除時目錄要跟紙一起往左讓，扣了會整塊往右彈一下
    private var pinned: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).minY
            layers
                .frame(width: model.screen.width, height: model.screen.height, alignment: .topLeading)
                .offset(y: -origin)
        }
    }

    private var layers: some View {
        ZStack(alignment: .topLeading) {
            // 後面的紙整個霧掉（多米 2026-11-22 看過對照圖選的；原本是黑色暗幕、上面那截看得到紙）
            Veil(solidColor: Tok.Col.scrim)
                .modifier(DirSlideFade(slide: model.slide))
                .contentShape(Rectangle())
                .onTapGesture { model.tapOut() }
                .accessibilityLabel(model.editing ? Words.doneEditing : Words.closeDir)
                .accessibilityAddTraits(.isButton)
            if model.stage > 1 {
                sheet
                    .coordinateSpace(name: DirPanel.space)
                    .modifier(DirSlideMove(slide: model.slide, travel: model.travel))
            }
        }
    }

    /// 搜尋的字變了。字清空時鍵盤也收（搬行模式照舊）；
    /// 結束搜尋回到磚格時停回正在看的那張所在頁。搜尋中格子藏著沒拆，跟著回到第一頁（本來就在第一頁不再設一次：設一次整個目錄、搜尋結果就多算一次）
    private func searchChanged() {
        let plain = model.movingItem == nil
        if plain, model.query.isEmpty, searchFocused {
            searchFocused = false
        }
        if plain, model.isOpen, !model.searching {
            model.seekOpenPage()
            return
        }
        guard model.page != 0 else { return }
        model.page = 0
        model.gridTouch.scroll(toPage: 0, animated: false)
    }

    /// 「有值＝開著」的那種狀態，換成提示框要的開關
    private func flag(_ path: ReferenceWritableKeyPath<DirModel, String?>) -> Binding<Bool> {
        Binding(get: { model[keyPath: path] != nil }, set: { open in
            if !open {
                model[keyPath: path] = nil
            }
        })
    }

    private var deleteTitle: String {
        Words.deleteTitle(model.askDelete.flatMap { store.book.note($0) }.map { Labels.label($0) } ?? "")
    }

    @ViewBuilder private var folderChoices: some View {
        if let id = model.putInFor {
            ForEach(Seats.seatedEntries(store.book).compactMap(\.folder)) { folder in
                Button(folder.name) { model.moveInto(id, folder: folder.id) }
            }
            Button(Words.newFolder) { model.makeFolder(for: id) }
        }
        Button(Words.cancel, role: .cancel) {}
    }

    // MARK: 面板

    private var sheet: some View {
        ZStack(alignment: .topLeading) {
            // 面板的底：上緣圓角，從 dirPeek 往下鋪到底（點到面板空白處不會穿過去收起）；上緣幾乎沒影子（1.1）
            RoundedRectangle(cornerRadius: Tok.Shape.radiusLg, style: .continuous)
                .fill(Tok.Col.surface)
                .padding(.top, Tok.Shape.dirPeek)
                .padding(.bottom, -Tok.Shape.radiusLg)
                .onTapGesture {}
                .accessibilityHidden(true)
            VStack(spacing: Tok.Space.zero) {
                grabber
                if model.stage > 2 {
                    if let item = model.movingItem {
                        DirMoveBar(model: model, item: item)
                    }
                    topBar
                }
                if model.stage > 3 {
                    content
                } else {
                    Spacer(minLength: Tok.Space.zero)
                }
                dots
                // 搬行時「最近刪除」「設定」兩列藏起來（2.2 第 4 項）
                if model.movingItem == nil {
                    rows
                }
            }
            .padding(.top, Tok.Shape.dirPeek)
            .padding(.bottom, model.safeBottom)
            // VoiceOver 鎖在目錄裡（不會滑到後面的紙）；兩指 Z 字＝點露出的紙（1.1 accessibilityViewIsModal、onAccessibilityEscape）
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(model.shown ? .isModal : [])
            .accessibilityAction(.escape) { model.tapOut() }
            if model.stage >= DirModel.folderStep {
                DirFolderLayer(model: model)
                    .frame(width: model.screen.width, height: model.screen.height)
                    .allowsHitTesting(model.openFolder != nil && !model.folderHidden)
                    // VoiceOver 鎖在打開的資料夾裡；兩指 Z 字收起（1.1 accessibilityViewIsModal、onAccessibilityEscape）
                    .accessibilityElement(children: .contain)
                    .accessibilityAddTraits(model.openFolder == nil ? [] : .isModal)
                    .accessibilityAction(.escape) { model.closeFolder() }
                    .accessibilityHidden(model.openFolder == nil)
            }
            DirGhostView(ghost: model.ghost)
            // 選單淡入淡出（動畫只包這一層，不牽連磚的換位與抖動）
            ZStack {
                if let menu = model.menu, let note = store.book.note(menu.id), !note.deleted {
                    DirMenuView(model: model, menu: menu, note: note, current: note.id == store.currentID)
                        .transition(.opacity)
                }
            }
            .animation(Tok.Motion.fade, value: model.menu?.id)
            if let launch = model.launch {
                DirLaunchView(launch: launch, size: model.screen) { model.close(fade: true) }
            }
        }
        .frame(width: model.screen.width, height: model.screen.height, alignment: .topLeading)
    }

    /// 頂端把手：點一下收起、往下拉跟著手指收下去。抖動中、選單開著時不能拉
    private var grabber: some View {
        Capsule()
            .fill(Tok.Col.textSecondary)
            .opacity(Tok.Shape.handleOff)
            .frame(width: Tok.Shape.handleSolo, height: Tok.Shape.dirGrab)
            .frame(maxWidth: .infinity)
            .frame(height: Tok.Shape.hitMin)
            .contentShape(Rectangle())
            // 點和拉用同一個手勢分：另外掛一個點的話，拉要等點放棄（走約 45 點）才成立，拉不到那麼遠就放會被當成點、直接收掉
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .onChanged { model.grabMoved($0.translation) }
                    .onEnded { model.grabEnded($0.translation, velocity: Motions.downSpeed($0)) }
            )
            .accessibilityLabel(model.editing ? Words.doneEditing : Words.closeDir)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { model.tapOut() }
    }

    /// 搜尋列＋新的一張；抖動中右邊那顆換成「完成」，搜尋中（框有焦點或有字）換成 ×。
    /// 搬行模式：「新的一張」在上面那排（DirMoveBar），這裡只剩搜尋框
    private var topBar: some View {
        let hint = model.movingItem == nil ? Words.searchAll : Words.moveFind
        return HStack(spacing: Tok.Space.md) {
            HStack(spacing: Tok.Space.sm) {
                Image(systemName: "magnifyingglass")
                    .font(Tok.Font.body)
                    .foregroundColor(Tok.Col.textSecondary)
                // 提示字深紫 70%；清除鈕只在打字中出現（1.1 placeholderTextColor、clearButtonMode while-editing）
                TextField(text: typing, prompt: Text(hint).foregroundColor(Tok.Col.textMuted)) { Text(hint) }
                    .font(Tok.Font.body)
                    .foregroundColor(Tok.Col.textPrimary)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .focused($searchFocused)
                    .disabled(model.editing)
                if searchFocused, !model.query.isEmpty, model.movingItem != nil {
                    Button { model.query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(Tok.Font.body)
                            .foregroundColor(Tok.Col.textSecondary)
                    }
                    .accessibilityLabel(Words.clearSearch)
                }
            }
            .padding(.horizontal, Tok.Space.md)
            .frame(height: Tok.Shape.hitMin)
            .background(RoundedRectangle(cornerRadius: Tok.Shape.radiusSm, style: .continuous).fill(Tok.Col.searchFill))
            .opacity(model.editing ? Tok.Motion.pressDim : 1)
            if model.editing {
                Button { model.editing = false } label: {
                    Text(Words.done)
                        .font(Tok.Font.headline)
                        .foregroundColor(Tok.Col.textPrimary)
                        .padding(.horizontal, Tok.Space.lg)
                        .frame(height: Tok.Shape.hitMin)
                        .background(Capsule().fill(Tok.Col.page))
                }
            } else if ending {
                Button {
                    searchFocused = false
                    model.endSearch()
                } label: {
                    Image(systemName: "xmark")
                        .font(Tok.Font.barIcon)
                        .foregroundColor(Tok.Col.textPrimary)
                        .frame(width: Tok.Shape.hitMin, height: Tok.Shape.hitMin)
                        .frost(Circle(), interactive: true)
                }
                .buttonStyle(FrostPress())
                .accessibilityLabel(Words.endSearch)
                .bigPeek(Words.endSearch, symbol: "xmark")
            } else if model.movingItem == nil {
                Button { model.add() } label: {
                    Image(systemName: "plus")
                        .font(Tok.Font.headline)
                        .foregroundColor(Tok.Col.textPrimary)
                        .frame(width: Tok.Shape.hitMin, height: Tok.Shape.hitMin)
                        .background(Circle().fill(Tok.Col.page))
                }
                .accessibilityLabel(Words.newNote)
                .bigPeek(Words.newNote, symbol: "plus")
            }
        }
        .padding(.horizontal, Tok.Space.gutter)
        .padding(.bottom, Tok.Space.sm)
    }

    /// 右邊那顆換成 ×：框有焦點、或框裡有字（帶回來的字、捲結果收了鍵盤）。搬行模式照舊是「搬到新的一張」
    private var ending: Bool {
        model.movingItem == nil && (searchFocused || !model.query.isEmpty)
    }

    /// 框裡的字：注音還沒選字時跟結果用的字不一樣（DirModel+Search）
    private var typing: Binding<String> {
        Binding(get: { model.searchBox.typed }, set: { model.searchTyped($0) })
    }

    /// 提示條底緣停在頁點上方 12：頁點在格子區正下方（上下各留 8），目錄全開時面板座標就是螢幕座標
    private func tellToast() {
        let frame = model.gridFrame
        let floor: CGFloat? = model.isOpen && frame.height > 0 ? frame.maxY + Tok.Space.sm - Tok.Shape.toastGap : nil
        if store.toasts.dirFloor != floor {
            store.toasts.dirFloor = floor
        }
    }

    /// 搜尋時格子藏起來、不拆：開始搜尋、清掉搜尋不用把整面磚拆掉再全部重建
    private var content: some View {
        ZStack(alignment: .topLeading) {
            grid
                .opacity(model.searching ? 0 : 1)
                .allowsHitTesting(!model.searching)
                .accessibilityHidden(model.searching)
            if model.searching, model.movingItem == nil {
                DirSearchList(store: store, model: model)
            } else if model.searching {
                DirPickGrid(store: store, model: model)
            }
        }
    }

    /// 多頁：一頁放幾列照格子區的高度算，放不下往右一頁；整頁翻是系統的分頁捲動（DirHook 掛上去的）
    private var grid: some View {
        GeometryReader { proxy in
            let frame = proxy.frame(in: .named(DirPanel.space))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: Tok.Space.zero) {
                    ForEach(Array(model.pages.enumerated()), id: \.offset) { number, items in
                        DirPageView(model: model, page: pageLook(items))
                            .equatable()
                            .padding(.horizontal, Tok.Space.lg)
                            .padding(.top, Tok.Space.sm + Tok.Space.md)
                            .frame(width: model.screen.width, height: proxy.size.height, alignment: .topLeading)
                            .accessibilityElement(children: .contain)
                            .accessibilityLabel(model.pages.count > 1 ? Words.pageVoice(number + 1, model.pages.count) : "")
                    }
                }
                .background(DirHook(touch: model.gridTouch))
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .onAppear { model.gridFrame = frame }
            .onChange(of: frame) { model.gridFrame = $0 }
        }
    }

    private func pageLook(_ items: [Seats.Entry]) -> DirPage {
        DirPage(
            items: items, currentID: store.currentID, editing: model.editing, dragID: model.drag?.id, cell: model.cellWidth,
            moving: model.movingItem != nil
        )
    }

    /// 頁點：幾頁幾個，亮的是現在這頁；只有一頁不印
    @ViewBuilder private var dots: some View {
        let count = model.pages.count
        if !model.searching, count > 1 {
            let now = min(model.page, count - 1)
            HStack(spacing: Tok.Space.sm) {
                ForEach(0 ..< count, id: \.self) { index in
                    Circle()
                        .fill(Tok.Col.textSecondary)
                        .opacity(index == now ? 1 : Tok.Shape.handleOff)
                        .frame(width: Tok.Shape.pageDot, height: Tok.Shape.pageDot)
                }
            }
            .padding(.vertical, Tok.Space.sm)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Words.pageVoice(now + 1, count))
        }
    }

    /// 最近刪除、設定：固定在格子下面，每一頁都看得到。頁面蓋在目錄上面推進來，目錄不收：按返回就回到目錄（2026-11-24 芹查 #5、#6）
    private var rows: some View {
        VStack(spacing: Tok.Space.zero) {
            if model.trashed > 0 {
                row("trash", Words.trash, count: model.trashed) { onRoute(.trash) }
                    .accessibilityLabel(Words.trashVoice(model.trashed))
            }
            row("gearshape", Words.settings, count: nil, dot: true) { onRoute(.settings) }
        }
        .padding(.horizontal, Tok.Space.lg)
        .disabled(model.editing)
    }

    /// dot＝這一列跟著成就的小紅點（「設定」：拿到新貼紙就亮，進設定看到成就卡就消）
    private func row(_ symbol: String, _ title: String, count: Int?, dot: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Tok.Space.sm) {
                Image(systemName: symbol)
                Text(title)
                if dot {
                    AchievementDotInline(book: store.achievements)
                }
                Spacer()
                if let count {
                    Text(String(count))
                }
                Image(systemName: "chevron.right").font(Tok.Font.label)
            }
            .font(Tok.Font.body)
            .foregroundColor(Tok.Col.textSecondary)
            .padding(.vertical, Tok.Space.md)
            .frame(minHeight: Tok.Shape.hitMin)
            .overlay(alignment: .top) { Tok.Col.separator.frame(height: 1 / scale) }
            .contentShape(Rectangle())
        }
    }
}
