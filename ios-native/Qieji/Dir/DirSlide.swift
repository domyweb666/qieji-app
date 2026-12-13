import SwiftUI
import UIKit

/// 面板滑到哪。拉把手時每一格都改：自己一份，只有面板的位置、後面的霧跟著動，裡面的磚和整個目錄不重算（2026-11-26 效能審查第 3 條）
///
/// 這裡不用 @Published，改成「值改完才通知」。@Published 是改之前就通知：
/// withAnimation 會把排著的重畫當場做掉，如果剛好卡在「通知了、還沒改」中間，面板讀到舊的 progress 0，
/// 這次通知就被用掉了，之後不會再畫，面板永遠卡在螢幕外、只剩霧（霧晚一點畫，讀到 1）。
/// 11/26、12/13 兩次、三個情境都是這個（2026-12-13 limrun 量到時序）。改完才通知，之後不管什麼時候畫，讀到的都是新值。
/// 別改回 @Published：DirSlideOrderTests 會擋
final class DirSlide: ObservableObject {
    /// 0＝收起、1＝全開
    var progress: CGFloat = 0 {
        didSet { settled(progress != oldValue) }
    }

    /// 這次用淡的不用滑的
    var fading = false {
        didSet { settled(fading != oldValue) }
    }

    /// 用淡的那次，把手把面板往下拉了多少（收起時留在那裡淡掉）
    var pulled: CGFloat = 0 {
        didSet { settled(pulled != oldValue) }
    }

    /// 值已經放好了才叫畫面重畫（在 withAnimation 裡改的，照樣跟著那次動畫）
    private func settled(_ changed: Bool) {
        if changed {
            objectWillChange.send()
        }
    }
}

/// 面板滑到哪：放在 slide（拉把手每一格只重畫面板的位置）
extension DirModel {
    var progress: CGFloat {
        get { slide.progress }
        set { slide.progress = newValue }
    }

    var fading: Bool {
        get { slide.fading }
        set { slide.fading = newValue }
    }

    var pulled: CGFloat {
        get { slide.pulled }
        set { slide.pulled = newValue }
    }
}

/// 面板跟著 DirSlide 移、淡（只有這層看著它）
struct DirSlideMove: ViewModifier {
    @ObservedObject var slide: DirSlide
    let travel: CGFloat

    func body(content: Content) -> some View {
        content
            .offset(y: slide.fading ? slide.pulled : travel * (1 - slide.progress))
            // 整塊當成一張淡出：不這樣的話裡面每一層各自變透明，點磚打開時底下那一面磚會透出來閃一下
            .compositingGroup()
            .opacity(slide.fading ? Double(slide.progress) : 1)
    }
}

/// 下一格畫面才做：這一刻改的東西先畫出去，再開始動畫。
/// 主佇列（DispatchQueue.main.async）不行：從觸控、提示框按鈕叫的話，主佇列在同一輪就跑，比畫面還早。
/// 刪除這張回目錄時就是這樣：升起那一下逼 SwiftUI 當場先畫，面板那層讀到還沒改的位置、之後不再更新，
/// 面板卡在螢幕外、只剩霧升起來（2026-11-26 整晚第 9 項量到）
final class NextFrame: NSObject {
    private let work: () -> Void

    private init(_ work: @escaping () -> Void) {
        self.work = work
    }

    static func run(_ work: @escaping () -> Void) {
        // 畫面計時器抓著自己，跑完放掉
        let link = CADisplayLink(target: NextFrame(work), selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
    }

    @objc private func tick(_ link: CADisplayLink) {
        link.invalidate()
        work()
    }
}

/// 後面的霧跟著面板開多少
struct DirSlideFade: ViewModifier {
    @ObservedObject var slide: DirSlide

    func body(content: Content) -> some View {
        content.opacity(Double(slide.progress))
    }
}
