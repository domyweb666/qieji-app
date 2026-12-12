import SwiftUI
import UIKit

/// 放在捲動區的內容後面：手指一碰就把觸控交給裡面的按鈕，不先等 0.15 秒看是不是要捲。
/// 等的話點得快時，按下跟放開在手指離開之後才一起到，按鈕看起來沒反應
/// （番茄帳 2026-11-25 模擬器量過；豆鍵成就照搬，茄記 2026-12-13 再照搬）。
/// 茄記自己的紙（LineList）、切換清單（SwitchPanel）是 UIKit 捲動區，本來就關了；SwiftUI 的 ScrollView 沒有這個開關，只能往上找到捲動區自己關。
/// 外面還包著捲動區的（設定頁裡那一排橫的）一起關。只找到這一頁為止（碰到畫面控制器的底層就停），導覽、彈出視窗那幾層的捲動不動。
/// 一滑起來系統照樣取消按鈕的觸控。用在設定頁的成就卡和成就頁
struct PromptTouches: UIViewRepresentable {
    func makeUIView(context _: Context) -> UIView {
        Finder()
    }

    func updateUIView(_: UIView, context _: Context) {}

    private final class Finder: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            var parent = superview
            while let view = parent {
                (view as? UIScrollView)?.delaysContentTouches = false
                if view.next is UIViewController {
                    break
                }
                parent = view.superview
            }
        }
    }
}
