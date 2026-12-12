import SwiftUI

/// 一張貼紙的詳情（2026-12-13 照豆鍵 AchievementDetailView）：日期膠囊、名字、條件、大貼紙。
/// 大貼紙可以用手指拖著轉（有上限角度，放開彈回），一條斜的反光跟著角度走、只落在貼紙上（用貼紙圖本身當遮罩）。
/// 新拿到的（還沒點開看過）打開時貼紙「啪」貼上來。減少動態開著：不轉、不貼。整頁蓋上來，打開就算看過了
struct AchievementDetail: View {
    @ObservedObject var book: AchievementBook
    let item: Achievement

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 已經貼好了。新拿到的一開始是 false，打開時貼上來
    @State private var stuck: Bool
    @State private var tilt = StickerTilt.rest
    /// 這次拖動開始時的角度；沒在拖是 nil
    @State private var dragStart: StickerTilt?

    init(book: AchievementBook, item: Achievement) {
        _book = ObservedObject(wrappedValue: book)
        self.item = item
        _stuck = State(initialValue: !book.isFresh(item.id))
    }

    private var date: Date? {
        book.unlockedAt(item.id)
    }

    private var got: Bool {
        date != nil
    }

    var body: some View {
        VStack(spacing: Tok.Space.zero) {
            dateCapsule
            Text(Words.achShownTitle(item, got: got))
                .font(Tok.Font.title)
                .foregroundColor(Tok.Col.achCream)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Tok.Space.gutter)
                .accessibilityAddTraits(.isHeader)
            Text(Words.achShownDetail(item, got: got))
                .font(Tok.Font.body)
                .foregroundColor(Tok.Col.achCreamSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Tok.Space.sm)
            stage
            if !reduceMotion {
                Text(got ? Words.achHintGot : Words.achHintLocked)
                    .font(Tok.Font.footnote)
                    .foregroundColor(Tok.Col.achCreamTertiary)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, Tok.Space.md)
                    .accessibilityHidden(true)
            }
            Button(Words.achClose) { dismiss() }
                .buttonStyle(AchievementButtonStyle())
        }
        .padding(.horizontal, Tok.Space.xl)
        .padding(.top, Tok.Space.xxl)
        .padding(.bottom, Tok.Space.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            ZStack {
                Tok.Col.achBackground
                RadialGradient(
                    colors: [got ? Tok.Col.achSpotOn : Tok.Col.achSpotOff, .clear],
                    center: UnitPoint(x: UnitPoint.center.x, y: Tok.Shape.achSpotY),
                    startRadius: Tok.Space.zero,
                    endRadius: Tok.Shape.achSpotRadius
                )
            }
            .ignoresSafeArea()
        }
        // 深底上狀態列的黑字看不清楚：這頁蓋滿整個螢幕，狀態列先收起來
        .statusBarHidden()
        .accessibilityAction(.escape) { dismiss() }
        .onAppear(perform: appear)
    }

    /// 「2026/12/13 拿到」「還沒拿到」
    private var dateCapsule: some View {
        if let date {
            return AchievementPill(text: Words.achGotOn(date))
        }
        return AchievementPill(text: Words.achNotYet, color: Tok.Col.achCreamSecondary)
    }

    /// 放大貼紙的地方。整塊都能拖（手指不用剛好按在貼紙上）
    private var stage: some View {
        GeometryReader { box in
            let side = min(min(box.size.width, box.size.height) * Tok.Shape.achStageFill, Tok.Shape.achStageMax)
            sticker(side)
                .frame(width: box.size.width, height: box.size.height)
        }
        .frame(minHeight: Tok.Shape.achStageMin)
        .contentShape(Rectangle())
        .gesture(turn, including: reduceMotion ? .none : .all)
    }

    private func sticker(_ side: CGFloat) -> some View {
        StickerView(item: item, got: got, size: side)
            .overlay { glare }
            .rotationEffect(.degrees(Tok.Shape.achStickerTurn))
            .rotation3DEffect(.degrees(tilt.y), axis: (x: 0, y: 1, z: 0), perspective: Tok.Shape.achPerspective)
            .rotation3DEffect(.degrees(tilt.x), axis: (x: 1, y: 0, z: 0), perspective: Tok.Shape.achPerspective)
            .scaleEffect(stuck ? 1 : Tok.Shape.achStickFromScale)
            .rotationEffect(.degrees(stuck ? 0 : Tok.Shape.achStickFromTurn))
            .offset(y: stuck ? Tok.Space.zero : Tok.Shape.achStickFromLift)
            .opacity(stuck ? 1 : 0)
    }

    /// 反光：一條斜的亮帶，左右轉時從一邊掃到另一邊；用貼紙圖本身當遮罩，只亮在貼紙形狀上
    private var glare: some View {
        let center = Tok.Shape.achGlareRest + CGFloat(tilt.y / Tok.Shape.achTiltLimit) * Tok.Shape.achGlareSweep
        return LinearGradient(
            stops: [
                .init(color: Tok.Col.achGlareClear, location: Tok.Shape.achGlareFrom),
                .init(color: Tok.Col.achGlareBright, location: Tok.Shape.achGlarePeak),
                .init(color: Tok.Col.achGlareSoft, location: Tok.Shape.achGlareFade),
                .init(color: Tok.Col.achGlareClear, location: Tok.Shape.achGlareTo),
            ],
            startPoint: UnitPoint(x: center - Tok.Shape.achGlareSpan, y: Tok.Shape.achGlareTop),
            endPoint: UnitPoint(x: center + Tok.Shape.achGlareSpan, y: Tok.Shape.achGlareBottom)
        )
        .mask { StickerArt(item: item) }
        .opacity(got ? 1 : Tok.Shape.achGlareLocked)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 拖著轉：只有一個 DragGesture(minimumDistance: 0)，不疊點擊手勢（疊了拖要走約 45 點才成立，茄記 2.0.1 踩過）。
    /// 上下拖轉 X 軸、左右拖轉 Y 軸，各自有上限；放開彈回原本的角度
    private var turn: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let start = dragStart ?? tilt
                if dragStart == nil {
                    dragStart = tilt
                }
                tilt = StickerTilt(
                    x: StickerTilt.clamp(start.x - Double(value.translation.height) * Tok.Shape.achTiltGain),
                    y: StickerTilt.clamp(start.y + Double(value.translation.width) * Tok.Shape.achTiltGain)
                )
            }
            .onEnded { _ in
                dragStart = nil
                withAnimation(Tok.Motion.achSettle) {
                    tilt = .rest
                }
            }
    }

    private func appear() {
        book.markSeen(item.id)
        guard !stuck else { return }
        if reduceMotion {
            stuck = true
        } else {
            withAnimation(Tok.Motion.achStick) {
                stuck = true
            }
        }
    }
}

/// 大貼紙的角度（度）。沒人碰時微微斜著放（照原型）
private struct StickerTilt: Equatable {
    static let rest = StickerTilt(x: Tok.Shape.achRestTiltX, y: Tok.Shape.achRestTiltY)

    var x: Double
    var y: Double

    static func clamp(_ degrees: Double) -> Double {
        min(Tok.Shape.achTiltLimit, max(-Tok.Shape.achTiltLimit, degrees))
    }
}
