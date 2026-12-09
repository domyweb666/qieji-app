import SwiftUI
import UIKit

/// 清單名膠囊裡的 ▾ 轉多少（2.2 第 6 項）：0＝▾、1＝▴
enum ChevronTurn {
    /// 切換清單往下拉了 pulled 點（0＝全開、span＝整個面板高）：拉越多轉回去越多
    static func amount(pulled: CGFloat, span: CGFloat) -> CGFloat {
        guard span > 0 else { return 0 }
        return 1 - min(1, max(0, pulled / span))
    }

    /// 轉幾度（弧度）：1＝半圈
    static func radians(_ amount: CGFloat) -> CGFloat {
        .pi * min(1, max(0, amount))
    }
}

/// ▾ 那一小塊用原生畫：切換清單升起、收起、被手指拉著時，面板直接改這一塊的 transform，
/// 跟面板同一個動畫器（同一條彈簧）；標題列、紙都不用重畫。
/// 轉的是裡面那張圖，外面這層的位置留給 SwiftUI 排（有 transform 的 view 不能讓別人改 frame）
final class PillChevronView: UIView {
    /// 畫面上所有的 ▾（換紙途中兩張紙的標題列可能同時在）
    private static let all = NSHashTable<PillChevronView>.weakObjects()
    /// 現在轉到哪：新掛上的照這個起步
    private static var turned: CGFloat = 0
    private let mark = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        mark.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(font: Tok.Font.chevronUI))
        mark.tintColor = UIColor(Tok.Col.textSecondary)
        addSubview(mark)
        mark.transform = CGAffineTransform(rotationAngle: ChevronTurn.radians(Self.turned))
        Self.all.add(self)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    /// 轉到 amount（0＝▾、1＝▴）。在面板的動畫器裡叫就跟著那條彈簧走；在外面叫就直接到
    static func turn(_ amount: CGFloat) {
        turned = min(1, max(0, amount))
        let spin = CGAffineTransform(rotationAngle: ChevronTurn.radians(turned))
        for view in all.allObjects {
            view.mark.transform = spin
        }
    }

    override var intrinsicContentSize: CGSize {
        mark.image?.size ?? .zero
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        mark.bounds = CGRect(origin: .zero, size: intrinsicContentSize)
        mark.center = CGPoint(x: bounds.midX, y: bounds.midY)
    }
}

/// 膠囊裡放 ▾ 的地方
struct PillChevron: UIViewRepresentable {
    func makeUIView(context _: Context) -> PillChevronView {
        PillChevronView(frame: .zero)
    }

    func updateUIView(_: PillChevronView, context _: Context) {}

    func sizeThatFits(_: ProposedViewSize, uiView: PillChevronView, context _: Context) -> CGSize? {
        uiView.intrinsicContentSize
    }
}
