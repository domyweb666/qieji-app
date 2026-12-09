import UIKit

/// 輸入框裡打字的那一格。收鍵盤再按 ＋，輸入法照上次的（注音就還是注音，2.2 改版第 2 項 A）。
/// 為什麼會被重設：✓ 會把鍵盤整個收下去，下一次升起是重開一輪鍵盤，這一格沒說要用哪個輸入法，系統就給預設的（多半是英文）。
/// 行跟行之間換（LineTextView.carried）鍵盤一直開著，所以沒事；輸入框每次都是從收著升起來，才會中
final class ComposerField: UITextView {
    /// 上次在框裡用的輸入法。放在類別上：換紙時輸入框可能整個重做，記著的不能跟著丟
    private static var kept: UITextInputMode?
    /// 正在升起：這一輪鍵盤照記著的；過了就放手，地球鍵照常切得動
    private var carrying = false

    /// 系統自己也照這個名字記一份（重開 app 後第一次升起也照上次的）
    override var textInputContextIdentifier: String? {
        "org.domyweb.qieji.composer"
    }

    override var textInputMode: UITextInputMode? {
        guard carrying, let kept = ComposerField.kept, ComposerField.stillThere(kept) else { return super.textInputMode }
        return kept
    }

    private static func stillThere(_ mode: UITextInputMode) -> Bool {
        InputMemory.usable(mode.primaryLanguage, active: UITextInputMode.activeInputModes.map(\.primaryLanguage))
    }

    /// 升起：叫鍵盤的這一下交記著的輸入法給系統，下一拍放手
    func wake() -> Bool {
        carrying = true
        let became = becomeFirstResponder()
        DispatchQueue.main.async { [weak self] in
            self?.carrying = false
        }
        return became
    }

    /// 記下現在用的：要收之前、按地球鍵換了之後
    func remember() {
        guard isFirstResponder, let now = super.textInputMode, InputMemory.worth(now.primaryLanguage) else { return }
        ComposerField.kept = now
    }
}

/// 輸入法記憶的規則（抽出來給單元測試）
enum InputMemory {
    /// 值得記的輸入法：表情、聽寫不算（再開時跳出表情鍵盤更煩）
    static func worth(_ language: String?) -> Bool {
        guard let language, !language.isEmpty else { return false }
        return !["emoji", "dictation"].contains(language)
    }

    /// 記著的那個還在手機的鍵盤清單裡才用（使用者可能在設定裡刪掉了）；不在就照系統的
    static func usable(_ language: String?, active: [String?]) -> Bool {
        worth(language) && active.contains(language)
    }
}

extension ComposerHost {
    /// 這次改字是不是「按了一下 Return」：剛好多一個字，而且多的是換行（貼上一大段、刪字、選字確認都不算）
    static func typedReturn(prev: String, next: String) -> Bool {
        let breaks = { (text: String) in text.filter { $0 == "\n" }.count }
        return (next as NSString).length == (prev as NSString).length + 1 && breaks(next) == breaks(prev) + 1
    }

    /// 這次改字是不是貼上好幾行：多出來的那一段有換行、又不只是一個換行（按 Return、選字後按 Return 都不算）
    static func pastedMany(prev: String, next: String) -> Bool {
        guard next.contains(where: \.isNewline) else { return false }
        let old = Array(prev), new = Array(next)
        var head = 0
        while head < old.count, head < new.count, old[head] == new[head] {
            head += 1
        }
        var tail = 0
        while tail < old.count - head, tail < new.count - head, old[old.count - 1 - tail] == new[new.count - 1 - tail] {
            tail += 1
        }
        let added = new[head ..< new.count - tail]
        return added.count > 1 && added.contains(where: \.isNewline)
    }

    /// 框裡的字：跟紙上那一行同一個字級（系統內文大小 × 小 0.88、標準 1、大 1.15、特大 1.3），打字時和記下後一樣大
    static func font(_ scale: CGFloat) -> UIFont {
        Tok.Font.lineUI.withSize(Tok.Font.lineUI.pointSize * scale)
    }
}
