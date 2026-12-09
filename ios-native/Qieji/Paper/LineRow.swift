import SwiftUI
import UIKit

/// 一行要畫的東西
struct LineItem: Equatable {
    var id: String
    var text: String
    var done: Bool
}

/// 左右滑露出來的色帶上、字旁邊的圖示：跟按住一行的選單同一組（PaperView+RowMenu）
enum SwipeMark {
    static func icon(right: Bool, struck: Bool) -> String {
        guard right else { return "trash" }
        return struck ? "arrow.uturn.backward" : "strikethrough"
    }
}

/// VoiceOver 動作選單裡的一項
struct VoiceAct {
    let name: String
    let run: () -> Void
}

/// 紙上的一行：底下是滑動時露出來的「劃掉／刪除」，上面一張卡（字、把手、格線）。
/// 顯示和打字是同一個文字框：點下去字不會跳，游標落在點的位置。沒在打字時不收觸控，全部交給清單的手勢
final class LineRowView: UIView {
    private(set) var id = ""
    let card = UIView()
    let field = LineTextView(usingTextLayoutManager: false) // TextKit 1：行高照設定的 26，跟量高的同一套
    private let pitch = LinePitch()
    private let under = UIView()
    private let badge = UIView() // 色帶上的圖示＋字：一起淡進來、一起放大
    private let underIcon = UIImageView()
    private let underLabel = UILabel()
    let grip = GripDotsView()
    private let rule = UIView()
    private let fill = UIView() // 打字中整行提亮
    private let glow = UIView() // 剛記下的那行亮一下
    private let shade = UIView() // 按住變暗
    private let skin = GrainSkin() // 紙張材質：跟整張紙對齊，左右滑時跟著卡片走
    private var held = false // 拿起來拖著：材質跟著卡片走，放下才對回整張紙
    private var shown: LineItem?
    private var look: LineLook?
    private(set) var slide: CGFloat = 0
    /// 放手後滑回、滑出的動畫（手指再碰要接得住）
    var runner: UIViewPropertyAnimator?
    /// 已經在刪（滑出或淡出中）：不再收手勢
    var leaving = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        build()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    private func build() {
        under.isHidden = true
        under.isAccessibilityElement = false
        underLabel.textColor = UIColor(Tok.Col.textOnSwipe)
        underIcon.tintColor = UIColor(Tok.Col.textOnSwipe)
        underLabel.isAccessibilityElement = false
        badge.accessibilityElementsHidden = true
        badge.isUserInteractionEnabled = false
        addSubview(under)
        under.addSubview(badge)
        badge.addSubview(underIcon)
        badge.addSubview(underLabel)
        addSubview(card)
        fill.backgroundColor = UIColor(Tok.Col.rowEditingFill)
        fill.alpha = 0
        glow.backgroundColor = UIColor(Tok.Col.rowEditingFill)
        glow.alpha = 0
        shade.backgroundColor = UIColor(Tok.Col.pressedFill)
        shade.alpha = 0
        for part in [fill, glow, shade, rule, grip] {
            part.isUserInteractionEnabled = false
            part.isAccessibilityElement = false
        }
        field.backgroundColor = .clear
        field.isScrollEnabled = false
        field.layoutManager.delegate = pitch
        field.scrollsToTop = false
        field.textContainer.lineFragmentPadding = 0
        field.textContainerInset = UIEdgeInsets(top: Tok.Space.md, left: 0, bottom: Tok.Space.md, right: 0)
        field.isUserInteractionEnabled = false
        field.tintColor = UIColor(Tok.Col.accent)
        for part in [skin, fill, glow, shade, field, grip, rule] {
            card.addSubview(part)
        }
        card.layer.shadowColor = UIColor(Tok.Col.shadow).cgColor
        card.layer.shadowRadius = Tok.Shape.shadowRadius
        card.layer.shadowOffset = CGSize(width: 0, height: Tok.Shape.shadowY)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let size = bounds.size
        under.frame = CGRect(x: 0, y: 0, width: size.width, height: max(0, size.height - Tok.Shape.borderCard))
        // 卡片可能正被滑動（transform），位置改 bounds／center，不改 frame
        card.bounds = CGRect(origin: .zero, size: size)
        card.center = CGPoint(x: size.width / 2, y: size.height / 2)
        skin.frame = card.bounds
        alignGrain()
        fill.frame = card.bounds
        glow.frame = card.bounds
        shade.frame = card.bounds
        let textHeight = max(0, size.height - Tok.Shape.borderCard)
        field.frame = CGRect(x: Tok.Space.gutter, y: 0, width: LineMeasure.textWidth(size.width), height: textHeight)
        grip.frame = CGRect(x: size.width - Tok.Shape.hitMin, y: 0, width: Tok.Shape.hitMin, height: Tok.Shape.rowMin)
        rule.frame = CGRect(x: 0, y: textHeight, width: size.width, height: Tok.Shape.borderCard)
        placeLabel()
    }

    /// 材質跟整張紙對齊：這一行一換位置，就把卡片裡那張貼圖挪到對的相位（只挪、不重畫）
    override var frame: CGRect {
        didSet { alignGrain() }
    }

    override var center: CGPoint {
        didSet { alignGrain() }
    }

    private func alignGrain() {
        guard !held else { return }
        skin.place(top: frame.minY)
    }

    // MARK: 內容

    func show(_ item: LineItem, look: LineLook) {
        id = item.id
        let restyle = self.look != look
        self.look = look
        if restyle {
            card.backgroundColor = look.paper
            rule.backgroundColor = look.rule
            skin.use(look.grain)
            field.textContainerInset = UIEdgeInsets(top: look.pad, left: 0, bottom: look.pad, right: 0)
        }
        pitch.look = look
        let attrs = look.attributes(done: item.done)
        // 正在打字的那一行以文字框為準：外面塞字進來會打斷注音選字
        let typing = field.isFirstResponder
        let wordsMoved = field.text != item.text
        let styleMoved = restyle || shown?.done != item.done
        if wordsMoved ? (!typing || field.markedTextRange == nil) : (styleMoved && field.markedTextRange == nil) {
            let spot = typing ? field.selectedRange : nil
            field.attributedText = NSAttributedString(string: item.text, attributes: attrs)
            if let spot, spot.location + spot.length <= (item.text as NSString).length {
                field.selectedRange = spot
            }
        }
        // 沒變就不碰：打字中每個字都會走到這裡
        if restyle || shown?.done != item.done {
            field.typingAttributes = attrs
            field.accessibilityHint = item.done ? Words.struck : nil
        }
        shown = item
    }

    var editing = false {
        didSet {
            guard editing != oldValue else { return }
            field.isUserInteractionEnabled = editing
            fill.alpha = editing ? 1 : 0
        }
    }

    /// 剛記下的那行亮一下：捲回頂端那段時間亮著，之後慢慢淡掉
    func flash(wait: Double) {
        glow.layer.removeAllAnimations()
        glow.alpha = 1
        UIView.animate(withDuration: Tok.Motion.freshGlowSeconds, delay: wait, options: [.curveEaseOut, .allowUserInteraction]) {
            self.glow.alpha = 0
        }
    }

    // MARK: 按住

    /// 按住變暗：慢慢暗下來；退掉快一點，從現在看到的深淺接著走
    func press(_ down: Bool) {
        UIView.animate(
            withDuration: down ? Tok.Motion.rowPressInSeconds : Tok.Motion.rowPressOutSeconds, delay: 0,
            options: [.allowUserInteraction, .beginFromCurrentState, down ? .curveLinear : .curveEaseOut]
        ) { self.shade.alpha = down ? 1 : 0 }
    }

    /// 現在畫面上看到的深淺
    var seenShade: CGFloat {
        CGFloat(shade.layer.presentation()?.opacity ?? 0)
    }

    // MARK: 左右滑

    /// 開始滑：底下露出來的那一塊照現在劃掉了沒決定寫什麼（滑回去的途中不換字）。
    /// 字級照現在的系統設定；圖示、字、排法在這一次滑動裡只排一次（move 每一格只改位置和亮度）
    func beginSlide() {
        under.alpha = 1
        underLabel.font = UIFont.preferredFont(forTextStyle: .subheadline).bold
        iconLook = UIImage.SymbolConfiguration(font: Tok.Font.swipeIconUI())
        underLabel.text = nil // 下一格 move 照新的字級重排
        badge.transform = .identity
    }

    /// 移到哪（正的往右）。glow＝底下那個字多亮
    func move(to spot: CGFloat, glow: Double) {
        slide = spot
        card.transform = spot == 0 ? .identity : CGAffineTransform(translationX: spot, y: 0)
        guard spot != 0 else { return }
        let right = spot > 0
        labelLeading = right
        under.isHidden = false
        under.backgroundColor = UIColor(right ? Tok.Col.swipeStrikeBg : Tok.Col.swipeDeleteBg)
        let word = right ? (struckAtStart ? Words.unstrike : Words.strike) : Words.delete
        if underLabel.text != word {
            // 換字（開始滑、或換邊）才重排：每一格只動位置和亮度
            underLabel.text = word
            underIcon.image = UIImage(systemName: SwipeMark.icon(right: right, struck: struckAtStart), withConfiguration: iconLook)
            fitBadge()
        }
        badge.alpha = CGFloat(glow)
        placeLabel()
    }

    private var labelLeading = true
    private var iconLook = UIImage.SymbolConfiguration(font: Tok.Font.swipeIconUI())
    /// 滑動開始時這一行劃掉了沒
    var struckAtStart = false

    /// 越線那一刻圖示跟字一起放大，再彈回原本大小（跟震動同一刻）
    func popLabel() {
        let scale = Tok.Motion.swipeLabelArm
        badge.transform = CGAffineTransform(scaleX: scale, y: scale)
        UIView.animate(
            withDuration: Tok.Motion.swipeLabelSeconds, delay: 0, usingSpringWithDamping: Tok.Motion.swipeLabelDamping,
            initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState]
        ) { self.badge.transform = .identity }
    }

    /// 圖示和字排在一塊裡。圖示靠色帶外側（右滑在字左邊、左滑在字右邊）：露出來還很窄時先看到圖示
    private func fitBadge() {
        let text = underLabel.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
        let mark = underIcon.image?.size ?? .zero
        let gap = mark.width > 0 ? Tok.Shape.swipeIconGap : 0
        let size = CGSize(width: mark.width + gap + text.width, height: max(mark.height, text.height))
        badge.bounds = CGRect(origin: .zero, size: size)
        let iconX = labelLeading ? 0 : size.width - mark.width
        let textX = labelLeading ? mark.width + gap : 0
        underIcon.frame = CGRect(x: iconX, y: (size.height - mark.height) / 2, width: mark.width, height: mark.height)
        underLabel.frame = CGRect(x: textX, y: (size.height - text.height) / 2, width: text.width, height: text.height)
    }

    /// 滑回原位了：底下那塊收起來
    func settle() {
        slide = 0
        card.transform = .identity
        under.isHidden = true
    }

    /// 現在畫面上看到的位移（動畫途中讀得到）
    var seenSlide: CGFloat {
        card.layer.presentation()?.affineTransform().tx ?? slide
    }

    /// 圖示＋字那一塊靠色帶外側、上下置中（只改 center：放大動畫途中也不會被打斷）
    private func placeLabel() {
        let size = badge.bounds.size
        let edge = Tok.Space.gutter
        let x = labelLeading ? edge + size.width / 2 : under.bounds.width - edge - size.width / 2
        badge.center = CGPoint(x: x, y: under.bounds.midY)
    }

    // MARK: 拿起

    func lift(_ held: Bool, calm: Bool) {
        self.held = held
        layer.zPosition = held ? 1 : 0
        let scale = Tok.Motion.dragLiftScale
        card.layer.shadowPath = UIBezierPath(rect: card.bounds).cgPath
        UIView.animate(
            withDuration: Tok.Motion.dragLiftSeconds, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState, .curveEaseOut]
        ) {
            self.card.transform = held && !calm ? CGAffineTransform(scaleX: scale, y: scale) : .identity
            self.card.layer.shadowOpacity = held ? Float(Tok.Shape.shadowSoft) : 0
        }
    }

    // MARK: 回收

    /// 還回去之前清乾淨
    func clear() {
        runner?.stopAnimation(true)
        runner = nil
        layer.removeAllAnimations()
        card.layer.removeAllAnimations()
        leaving = false
        editing = false
        alpha = 1
        transform = .identity // 搬走時整行滑出去過（LineList departing）
        card.alpha = 1
        glow.layer.removeAllAnimations()
        glow.alpha = 0
        shade.layer.removeAllAnimations()
        shade.alpha = 0
        layer.zPosition = 0
        card.layer.shadowOpacity = 0
        held = false
        settle()
        field.delegate = nil
        field.onDeleteAtStart = nil
        field.accessibilityCustomActions = nil
    }
}

/// 每一行字的高釘死：系統排中文會自己把行撐高（26 變 28），行高就跟量的不一樣、三行的最後一行被切掉
final class LinePitch: NSObject, NSLayoutManagerDelegate {
    var look: LineLook?

    // swiftlint:disable:next function_parameter_count
    func layoutManager( // 系統定的樣子
        _: NSLayoutManager, shouldSetLineFragmentRect rect: UnsafeMutablePointer<CGRect>,
        lineFragmentUsedRect used: UnsafeMutablePointer<CGRect>, baselineOffset: UnsafeMutablePointer<CGFloat>,
        in _: NSTextContainer, forGlyphRange _: NSRange
    ) -> Bool {
        guard let look else { return false }
        rect.pointee.size.height = look.lineHeight
        used.pointee.size.height = look.lineHeight
        // 行高比字高多出來的上下各一半，字在每一行正中。
        // 以前照 1.1 貼著行底，多的全在字上面，字偏下約 3 點（2026-12-09 量模擬器截圖：上 20 下 14）
        let font = look.font
        baselineOffset.pointee = (look.lineHeight - font.ascender + font.descender) / 2 + font.ascender
        return true
    }
}

/// 把手：2 欄 × 3 列六個淺點
final class GripDotsView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override func draw(_: CGRect) {
        let dot = Tok.Shape.gripDot, gap = Tok.Shape.gripDotGap
        let size = CGSize(width: dot * 2 + gap, height: dot * 3 + gap * 2)
        let left = (bounds.width - size.width) / 2, top = (bounds.height - size.height) / 2
        UIColor(Tok.Col.grip).setFill() // 平常照舊；增加對比時拉到 3:1
        for col in 0 ..< 2 {
            for row in 0 ..< 3 {
                let x = left + CGFloat(col) * (dot + gap), y = top + CGFloat(row) * (dot + gap)
                UIBezierPath(ovalIn: CGRect(x: x, y: y, width: dot, height: dot)).fill()
            }
        }
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        setNeedsDisplay()
    }
}

extension UIFont {
    var bold: UIFont {
        guard let heavier = fontDescriptor.withSymbolicTraits(.traitBold) else { return self }
        return UIFont(descriptor: heavier, size: pointSize)
    }
}

/// 游標在最前面按 Backspace 時系統不會通知代理（沒有字可以刪），所以自己攔：空的一行拿掉（有字的不動）
final class LineTextView: UITextView {
    var onDeleteAtStart: (() -> Void)?
    /// 從另一行直接換過來：鍵盤沿用那一行正在用的（注音就還是注音）
    static var carried: UITextInputMode?

    /// 照現在排好的字畫一份（不重新排）：沒有游標、沒有選取，字剛改完也畫得到
    var drawn: UIView {
        let image = UIGraphicsImageRenderer(bounds: bounds).image { _ in
            traitCollection.performAsCurrent {
                let spot = CGPoint(x: textContainerInset.left, y: textContainerInset.top)
                layoutManager.drawGlyphs(forGlyphRange: layoutManager.glyphRange(for: textContainer), at: spot)
            }
        }
        return UIImageView(image: image)
    }

    override var textInputMode: UITextInputMode? {
        LineTextView.carried ?? super.textInputMode
    }

    override func deleteBackward() {
        if selectedRange.location == 0, selectedRange.length == 0, markedTextRange == nil, let onDeleteAtStart {
            onDeleteAtStart()
            return
        }
        super.deleteBackward()
    }
}
