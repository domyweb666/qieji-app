import SwiftUI
import UIKit

/// 搜尋框自己的狀態（不用重畫的放這裡）
final class DirSearchBox {
    /// 框裡現在的字：注音打了還沒選字也算。結果、格子藏不藏看的是 DirModel.query（選好字才換）
    var typed = ""
    /// 帶回上次的字：第一次點進框時全選，一打字就換掉
    var selectOnFocus = false
}

/// 目錄的搜尋框（2.2 第 3 項，多米 12/09 定入口 A）：注音組字中結果不跟著換、× 結束搜尋、從結果點進紙再開目錄帶回上次的字
extension DirModel {
    func endKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    /// 打開目錄時框裡放什麼字：正在看的這張是從搜尋結果點進來的（之後沒換過別張、沒結束搜尋），帶回那次的字；
    /// 其他（點磚進來的、換過別張的、按過 × 的）都是空的。搬行模式不帶
    func backQuery(move: String?) -> String {
        let back = move == nil && origin?.id == store.currentID
        let words = back ? origin?.query ?? "" : ""
        searchBox.selectOnFocus = !words.isEmpty
        return words
    }

    /// 框裡的字變了（只有手打的會走這裡）。注音還沒選字時結果先不換，不然每按一個注音符號就閃一次「找不到「ㄕㄨ」」；
    /// 選好字系統會再送一次。系統有時晚一點才把組字狀態清掉，所以下一輪再對一次
    func searchTyped(_ text: String) {
        searchBox.typed = text
        if text.isEmpty {
            forgetWords()
        }
        if Typing.composing {
            DispatchQueue.main.async { [weak self] in self?.settleTyped() }
        } else if query != text {
            query = text
        }
    }

    /// 組完字了：結果換成框裡的字
    func settleTyped() {
        guard !Typing.composing, query != searchBox.typed else { return }
        query = searchBox.typed
    }

    /// 右邊的 ×：清字、收鍵盤、回磚格；下次打開目錄也不帶回這次的字
    func endSearch() {
        forgetWords()
        query = ""
        endKeyboard()
    }

    /// 結束搜尋了：不再帶回上次的字
    private func forgetWords() {
        searchBox.selectOnFocus = false
        origin?.query = ""
    }
}

/// 現在接鍵盤的那一格是不是還在組字（注音打了、還沒選字）。系統沒有直接問「誰在接鍵盤」的方法：
/// 送一個動作給「現在接鍵盤的那一個」，讓它自己報到
enum Typing {
    private static var answered: UIResponder? // 問完馬上放掉

    static var composing: Bool {
        answered = nil
        UIApplication.shared.sendAction(#selector(UIResponder.qiejiAnswer(_:)), to: nil, from: nil, for: nil)
        let marked = (answered as? UITextInput)?.markedTextRange != nil
        answered = nil
        return marked
    }

    static func answer(_ responder: UIResponder) {
        answered = responder
    }
}

private extension UIResponder {
    @objc func qiejiAnswer(_: Any?) {
        Typing.answer(self)
    }
}
