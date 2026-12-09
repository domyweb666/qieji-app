import SwiftUI
import UIKit

@main
struct QiejiApp: App {
    @UIApplicationDelegateAdaptor(QiejiDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// 紙以外的畫面（紙上、目錄裡要去哪）
enum Route: String, Identifiable {
    case switcher // 切換清單（點左上清單名）
    case trash // 最近刪除
    case settings
    case full // 付費頁

    var id: String {
        rawValue
    }
}

/// 從右邊推進來的一整頁
enum Page: Hashable {
    case trash
    case settings
    case news
    case family
    case gestures // 設定「手勢」（2.2 第 6 項）
}

/// 根畫面：紙是家。打開就是上次那張紙，其他畫面都從紙上面升起來。
struct RootView: View {
    @StateObject private var store: Store
    /// 目錄面板的狀態。不讓根畫面看著它（看著的只有 DirHost）：目錄裡每動一格，紙不用跟著重畫
    @State private var dir: DirModel
    @State private var sheet: Route? // 從下面升起的表單：只有付費頁
    @State private var path: [Page] = [] // 推進來的頁
    @State private var switcher = SwitchModel() // 切換清單。不讓根畫面看著它：開、收的時候紙不用跟著重畫
    @State private var newsCard: News.Entry? // 更新後第一次打開跳一次的新功能卡片
    @State private var fullNotice = false // 1.0 開過同步的人：iCloud 同步改成完整版功能
    // 根畫面不看著這四個：看著的話同步時間、價格一變，整個根畫面就重算一次。要跟著它們變的那幾件各自用只看自己的小 modifier（Watch、LookScheme、CloudAsk）
    private var shop: Purchases {
        Purchases.shared
    }

    private var look: Look {
        Look.shared
    }

    private var cloud: CloudLink {
        CloudLink.shared
    }

    private var quick: QuickAction {
        QuickAction.shared
    }

    /// 假資料模式、跑單元測試：不碰 App Store
    private static var offline: Bool {
        let info = ProcessInfo.processInfo
        return info.arguments.contains("-demo") || info.environment["QIEJI_DEMO"] == "1"
            || info.environment["XCTestConfigurationFilePath"] != nil
    }

    init() {
        let made = RootView.makeStore()
        _store = StateObject(wrappedValue: made)
        _dir = State(initialValue: DirModel(store: made))
    }

    @Environment(\.scenePhase) private var phase

    /// 啟動參數帶 -demo、或環境變數 QIEJI_DEMO=1：用假資料、不讀不寫（模擬器截圖與手勢測試用）
    private static func makeStore() -> Store {
        let info = ProcessInfo.processInfo
        if info.arguments.contains("-demo") || info.environment["QIEJI_DEMO"] == "1" {
            return Demo.store()
        }
        // 跑單元測試時 app 也會被啟動：不讀不寫，免得測試在機器上留下一份存檔
        if info.environment["XCTestConfigurationFilePath"] != nil {
            return Store()
        }
        let real = Store(disk: Disk.standard())
        real.inbox = .app
        return real
    }

    var body: some View {
        // 最近刪除、設定從右邊推進一整頁（1.1 Stack）；紙是最底下那頁、沒有標題列
        NavigationStack(path: $path) {
            paperRoot
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Page.self) { page in
                    switch page {
                    case .trash: TrashPage(store: store)
                    case .settings:
                        SettingsPage(
                            store: store, shop: shop, cloud: cloud, look: look,
                            onFull: { sheet = .full }, onPage: { path.append($0) }
                        )
                    case .news: NewsPage()
                    case .family: FamilyPage()
                    case .gestures: GesturesPage(store: store)
                    }
                }
        }
        .tint(Tok.Col.accent)
        .overlay(alignment: .bottom) { ToastBar(store: store, toasts: store.toasts) }
        .sheet(item: $sheet) { _ in
            // 付費頁：系統表單，從下面升起、一次展開到全高（2026-11-14 多米真機：半高要再滑一次才看得到購買鍵）、往下拉可以關
            FullView(shop: shop, store: store) { sheet = nil }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(Tok.Shape.radiusLg)
        }
        // 外觀（跟隨系統／淺色／深色）：整個 app 連系統提示框、選單一起換
        .modifier(LookScheme(look: look))
        .onAppear {
            PerfMeter.shared.start()
            store.boot()
            TextSize.shared.load()
            look.load()
            PaperTexture.shared.load()
            warmUp()
            if !RootView.offline {
                shop.start() // 讀紙之後才問：先用手機上次記的結果，不等網路
                store.isFull = shop.full
                store.fullKnown = true // 知道買了沒才推小工具
                // 分享進來的字併進紙（免費）。正在拖一行、滑一行、拖磚時先等放手
                store.inboxHold = { [weak dir] in LineListView.current?.handling == true || dir?.drag != nil }
                cloud.store = store
                // 買過的人這一刻 shop.full 就是對的（start 裡先用上次記的）；重裝、換手機的第一次要等問過 Apple 才知道
                allowSync(full: shop.full)
                store.takeInbox(after: cloud)
                ReviewAsk.opened() // 評分提示要數「在幾個不同的日子打開過」
            }
            composeIfQuick()
        }
        .modifier(Watch(object: quick, value: { $0.asks }, action: { _ in composeIfQuick() }))
        .modifier(Watch(object: shop, value: { $0.asked }, action: { asked in
            // 問過 Apple 買了沒才決定：1.0 同步過、確定沒買的人跳「iCloud 同步改成完整版功能」。
            // 新功能卡片（更新後第一次打開跳一次）照樣記成看過，但上面那個這次有跳就不跳，一次只跳一個（1.1 _layout）
            guard asked, !RootView.offline else { return }
            allowSync(full: shop.full) // 知道買了沒了：等著這件事的（收件匣）可以動了
            let entry = News.take(firstRun: Prefs.shared.firstRun)
            if FullNotice.check(book: store.book, full: shop.full) {
                fullNotice = true
            } else {
                newsCard = entry
            }
        }))
        .alert(Words.fullNoticeTitle, isPresented: $fullNotice) {
            Button(Words.gotIt, role: .cancel) {}
            Button(Words.seeFull) { sheet = .full }
        } message: {
            Text(Words.fullNoticeBody)
        }
        .modifier(UnreadAlerts(store: store) {
            thawed()
            store.takeInbox(after: cloud)
            cloud.pull()
        })
        .alert(newsCard.map { Words.newsTitle($0.version) } ?? "", isPresented: Binding(get: { newsCard != nil }, set: {
            if !$0 {
                newsCard = nil
            }
        })) {
            Button(Words.ok) { newsCard = nil }
        } message: {
            Text(newsCard.map { $0.points.map { "・\($0)" }.joined(separator: "\n") } ?? "")
        }
        .onChange(of: phase) { now in
            if now == .active {
                if store.frozen {
                    KeyboardWatch.dismiss() // 先收鍵盤：打到一半的字要落在現在這張，不准跑到讀回來的紙上
                    store.thaw() // 打開時讀不到存檔：再讀一次
                    thawed()
                }
                store.purgeTrash()
                if !RootView.offline {
                    Task { await shop.refresh() } // 回到前景重問一次買了沒（退款、家人共享收回）
                    ReviewAsk.opened()
                    store.takeInbox(after: cloud) // 剛才在別的 app 分享進來的：要一輪新的，拉完才併。先叫：cloud 才知道回來了
                    cloud.pull() // 回到前景去 iCloud 拉一次（上面已經在拉就不會再拉）
                }
            } else {
                cloud.forgetWaiting()
                store.flush()
                cloud.pushSoon(now: true) // 進背景時不等，馬上傳
                Locks.shared.forgetAll() // 上鎖的紙：離開前景就忘掉這次驗過的，回來要再驗
            }
        }
        // 完整版買了沒：只聽 StoreKit（假資料模式固定當買了，見 makeStore）
        .onReceive(shop.$full) { full in
            if !RootView.offline {
                store.isFull = full
                if cloud.store != nil {
                    allowSync(full: full)
                }
            }
        }
        .modifier(CloudAsk(cloud: cloud))
        .onOpenURL { url in
            // 網址只准打開畫面、升起輸入框，不帶資料、解鎖不了任何東西（.vibe/安全標準.md 平台互動、授權段）。
            // 控制中心「記一行」：qieji://new → 回到紙、升起輸入框；完整版功能（1.1 片 B4），沒買的打開付費頁。
            // 鎖住的小工具：qieji://full → 付費頁
            switch url.host {
            case "new":
                if store.isFull {
                    composeNow()
                } else {
                    dir.close()
                    switcher.close()
                    sheet = .full
                }
            case "full":
                dir.close()
                sheet = .full
            default:
                break
            }
        }
    }

    /// 打開時讀不到、後來讀到了：1.1 的設定可能這時才搬過來，重看一次（先看同步開關，才准去 iCloud）
    private func thawed() {
        guard !store.frozen, !RootView.offline else { return }
        TextSize.shared.load()
        look.load()
        allowSync(full: shop.full)
    }

    /// iCloud 同步是完整版功能：買了而且開著才同步。手機上沒記過買了沒、Apple 也還沒回：先不當成「沒在同步」
    private func allowSync(full: Bool) {
        cloud.setAllowed(full && cloud.syncOn)
        cloud.setDeciding(cloud.syncOn && !full && !shop.asked)
    }

    /// 回到上次那張紙、升起輸入框
    private func composeNow() {
        dir.close()
        switcher.close()
        path.removeAll()
        sheet = nil
        store.requestCompose()
    }

    /// 主畫面長按圖示「記一行」：免費，買了沒都一樣
    private func composeIfQuick() {
        if quick.take() {
            composeNow()
        }
    }

    /// 紙、右下 ＋、目錄、切換清單疊在一起：紙是家，其他都從紙上面升起來
    private var paperRoot: some View {
        ZStack {
            if let note = store.current {
                // 換紙時同一個紙面換內容（不整個重做），新的那張自己淡入：見 PaperView
                PaperHost(
                    store: store, given: note, onTitle: { go(.switcher) }, onRoute: go,
                    onMoveLine: { dir.open(move: $0) }, onTrash: { dir.trashPaper($0) }
                )
                .equatable()
            }
        }
        // 右下 ＋ 畫在紙外面：換紙時一直停在原地（1.1 PageBarHost）；目錄升起時蓋過它
        .overlay(alignment: .bottomTrailing) {
            PlusButton(fab: store.fab, switcher: switcher) { store.plus.asks += 1 }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .ignoresSafeArea(.keyboard) // 鍵盤升起時停在原地淡掉，不跟著鍵盤往上跑
        }
        // 目錄蓋滿整個螢幕：放在 overlay，不然它會把後面的紙一起撐到狀態列底下
        .overlay { DirHost(store: store, model: dir, onRoute: go).equatable() }
        // 切換清單（點左上清單名）：自己做的底部面板，蓋在最上面
        .overlay { SwitchLayer(model: switcher) }
    }

    private var switchContent: SwitchPanelView.Content {
        let lists = Seats.switchList(store.book, recent: store.disk?.recent ?? [])
        return SwitchPanelView.Content(
            pinned: lists.pinned, recent: lists.recent, currentID: store.currentID, full: store.isFull,
            sameNames: Labels.sameNames(store.book.notes)
        )
    }

    /// 紙出來之後趁閒著先做好（切換清單的列、目錄，一次一步）：第一次打開就跟之後一樣快
    private func warmUp() {
        let switcher = switcher, dir = dir, store = store
        Covers.shared.warm(store.book.notes)
        IdleWork.shared.add { [content = switchContent] in switcher.panel.prepare(content) }
        for _ in 0 ..< 2 {
            IdleWork.shared.add { LineListView.current?.warmBench(LineListView.warmRows) }
        }
        for _ in 0 ..< DirModel.stages {
            IdleWork.shared.add { dir.warm() }
        }
        IdleWork.shared.start()
    }

    private func openSwitcher() {
        switcher.panel.show(switchContent, SwitchPanelView.Actions(
            newNote: { store.newNote() }, newPad: { store.newPad() }, open: { store.open($0) },
            manage: { dir.open() }, gone: { [weak switcher] in switcher?.isOpen = false }
        ))
        switcher.isOpen = true
    }

    /// 紙上、目錄裡要去別的畫面
    private func go(_ next: Route) {
        switch next {
        case .switcher:
            KeyboardWatch.dismiss()
            openSwitcher()
        case .trash:
            KeyboardWatch.dismiss()
            path.append(.trash)
        case .settings:
            KeyboardWatch.dismiss()
            path.append(.settings)
        case .full:
            sheet = .full
        }
    }
}

/// 畫面底下的一條提示（刪掉一行、清掉劃掉的行…），幾秒後自己收，可以按復原。
/// 照 1.1：系統材質的膠囊（iOS 26 液態玻璃）、長的字會換行、出現時 VoiceOver 唸出來
struct ToastBar: View {
    let store: Store
    @ObservedObject var toasts: Store.Toasts

    var body: some View {
        bar.animation(Tok.Motion.fade, value: toasts.now?.id)
    }

    @ViewBuilder private var bar: some View {
        if let toast = toasts.now {
            HStack(spacing: Tok.Space.lg) {
                Text(toast.text)
                    .font(Tok.Font.callout)
                    .foregroundColor(Tok.Col.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let undo = toast.undo {
                    Button(Words.undo) {
                        undo()
                        store.toast = nil
                    }
                    .font(Tok.Font.callout.weight(.semibold))
                    .foregroundColor(Tok.Col.accent)
                }
            }
            .padding(.horizontal, Tok.Space.lg)
            .padding(.vertical, Tok.Space.md)
            .frost(Capsule())
            .padding(.horizontal, Tok.Space.gutter)
            .padding(.bottom, Tok.Shape.fab + Tok.Space.xl)
            .transition(.opacity)
            .onAppear { UIAccessibility.post(notification: .announcement, argument: toast.text) }
            .task(id: toast.id) {
                try? await Task.sleep(nanoseconds: UInt64(Tok.Timing.toastStay * 1_000_000_000))
                if store.toast?.id == toast.id {
                    store.toast = nil
                }
            }
        }
    }
}

/// 假資料：模擬器看畫面、測手勢用
enum Demo {
    /// 平常不讀不寫。量流暢度（QIEJI_PERF=1）時接一個暫存資料夾的存檔，打字才會走到指紋與存檔；真的資料照樣不碰
    static func store() -> Store {
        let env = ProcessInfo.processInfo.environment
        var made = Demo.book()
        if let count = env["QIEJI_DEMO_ROWS"].flatMap(Int.init), count > 0 {
            made.notes[0].items = rows(min(count, Lines.max))
        }
        // 上鎖擋板（模擬器沒有臉）：QIEJI_DEMO_LOCK=1 把「想讀的書」鎖起來
        if env["QIEJI_DEMO_LOCK"] == "1", let spot = made.notes.firstIndex(where: { $0.title == "想讀的書" }) {
            made.notes[spot].locked = true
        }
        let last = made.notes.first?.id
        guard PerfMeter.on, let defaults = UserDefaults(suiteName: "qieji.perf") else {
            let demo = Store(book: made)
            demo.isFull = true
            return demo
        }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("qieji-perf")
        let demo = Store(book: made, disk: Disk(dir: dir, legacyDirs: [], defaults: defaults))
        demo.adopt(made, last: last)
        demo.isFull = true
        return demo
    }

    /// 長短混合的很多行（量千行紙用）
    private static func rows(_ count: Int) -> [Item] {
        let short = "第幾行", middle = "這一行中等長，會換成兩行左右，看捲動的時候高度對不對、有沒有跳一下"
        let long = String(repeating: "這一則很長，寫了好幾段想法，看量高和捲動會不會卡。", count: 6)
        return (1 ... count).map { index in
            let body = index % 7 == 0 ? long : (index % 3 == 0 ? middle : short)
            return Item(text: "\(index) \(body)", done: index % 11 == 0)
        }
    }

    /// 一張漸層圖存成封面檔，回傳代號
    static func cover() -> String? {
        let size = CGSize(width: Covers.width / 2, height: Covers.width / 4)
        let top = UIColor(Tok.note("purple").dot).cgColor, bottom = UIColor(Tok.note("green").dot).cgColor
        let picture = UIGraphicsImageRenderer(size: size).image { ctx in
            let fade = CGGradient(colorsSpace: nil, colors: [top, bottom] as CFArray, locations: nil)
            if let fade {
                ctx.cgContext.drawLinearGradient(fade, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }
        }
        guard let data = picture.jpegData(compressionQuality: Covers.quality) else { return nil }
        let code = Covers.shared.save(data)
        // 封面圖晚到（iCloud 還沒下載完）：QIEJI_DEMO_LATE=秒數，先拿掉、過這麼久才出現
        if let code, let late = ProcessInfo.processInfo.environment["QIEJI_DEMO_LATE"].flatMap(Double.init) {
            Covers.shared.remove(code)
            DispatchQueue.main.asyncAfter(deadline: .now() + late) { _ = Covers.shared.write(code, data) }
        }
        return code
    }

    static func book() -> Notebook {
        let now = Clock.now()
        var book = Notebook()
        var first = Note.blank(color: "purple", now: now)
        first.title = "今天想到的"
        first.items = [
            Item(text: "茄記改成 SwiftUI，先看紙面順不順"),
            Item(text: "這一行比較長，用來看換行之後行高對不對、字會不會貼到右邊的把手，還有長的行拖起來的樣子"),
            Item(text: "買牛奶"),
            Item(text: "已經想完的事", done: true),
            Item(text: "Mixed 中英 text with English words to check wrapping"),
            Item(text: "回信給出版社"),
        ] + (1 ... 30).map { Item(text: "第 \($0) 行") }
        var second = Tutorial.note(now: now - 1000)
        second.pinned = true
        var third = Note.blank(color: "green", now: now - 2000)
        third.title = "買菜"
        third.items = [Item(text: "青蔥"), Item(text: "豆腐")]
        var pad = Note.blank(color: "blue", now: now - 1500)
        pad.kind = "text"
        pad.title = "記事本"
        pad.body = "這是一張記事本。\n不分行，一整頁照你的意思寫。\n\n第二段在這裡。"
        // 封面圖：畫一張漸層當假照片（看清單的矮橫幅、磚上的照片）
        if let code = Demo.cover() {
            third.cover = code
        }
        book.notes = [first, second, third, pad]
        // 目錄要看得出翻頁、資料夾：再放二十幾張各種顏色的，其中四張收在一個資料夾裡
        let names = [
            "想讀的書", "影片點子", "這週要交", "睡前", "京都行程", "課程大綱", "會議", "講稿", "要催的", "報帳",
            "食譜", "禮物", "健身", "電影", "播客", "靈感", "待買", "修東西", "繳費", "植物", "貓", "旅費", "讀書會", "年度",
        ]
        for (index, name) in names.enumerated() {
            var note = Note.blank(color: NoteColor.keys[index % NoteColor.keys.count], now: now - Double(3000 + index))
            note.title = name
            note.items = [Item(text: name + "的第一行")]
            book.notes.append(note)
        }
        Seats.fixOrder(&book)
        if let order = book.order, order.count > 9 {
            let inside = Array(order[6 ... 9])
            book.folders = [Folder(id: "fdemo", name: "工作", ids: inside)]
            book.order = order.filter { !inside.contains($0) }
            book.order?.insert("fdemo", at: 6)
            Seats.fixOrder(&book)
        }
        return book
    }
}
