import SwiftUI

// 成就的兩個入口畫面（2.2 改版第 7 項；2026-12-13 照豆鍵的貼紙版改）：
// 設定頁最上面的成就卡（拿到幾張、一排拿到的小貼紙、「所有成就 ›」），和推進來的所有成就頁（進度環、分組格子、剪影、秘密問號）。
// 點一張貼紙打開詳情（AchievementDetail）。資料與規則在 Core/Achievements.swift，零件在 AchievementParts.swift。

/// 設定頁最上面的「成就」卡：深茄紫底，標題和拿到幾張，一排橫滑的小貼紙卡（新拿到的在前），最下面一列「所有成就 ›」。
/// 出現就算看到了：設定入口的小紅點消掉
struct AchievementsCard: View {
    @ObservedObject var book: AchievementBook
    /// 推進所有成就頁
    let onAll: () -> Void
    @State private var detail: Achievement?
    @Environment(\.displayScale) private var scale
    @ScaledMetric(relativeTo: .body) private var cardWidth: CGFloat = Tok.Shape.achEntryCard
    @ScaledMetric(relativeTo: .body) private var stickerSize: CGFloat = Tok.Shape.achEntrySticker

    var body: some View {
        VStack(alignment: .leading, spacing: Tok.Space.zero) {
            header
            strip
            Tok.Col.achSeparator.frame(height: 1 / scale)
            seeAll
        }
        .background(Tok.Col.achBackground, in: RoundedRectangle(cornerRadius: Tok.Shape.radiusLg))
        .clipShape(RoundedRectangle(cornerRadius: Tok.Shape.radiusLg))
        .padding(.top, Tok.Space.xl)
        .onAppear { book.markDotSeen() }
        .fullScreenCover(item: $detail) { AchievementDetail(book: book, item: $0) }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: Tok.Space.sm) {
            Text(Words.achievements)
                .font(Tok.Font.achCardTitle)
                .foregroundColor(Tok.Col.achCream)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Tok.Space.sm)
            Text(Words.achScore(book.count, book.total))
                .font(Tok.Font.callout)
                .monospacedDigit()
                .foregroundColor(Tok.Col.achCreamSecondary)
                .accessibilityLabel(Words.achProgressVoice(book.count, book.total))
        }
        .padding(.horizontal, Tok.Space.lg)
        .padding(.top, Tok.Space.lg)
        .padding(.bottom, Tok.Space.xs)
    }

    @ViewBuilder private var strip: some View {
        let items = book.strip
        if items.isEmpty {
            Text(Words.achStripEmpty)
                .font(Tok.Font.footnote)
                .foregroundColor(Tok.Col.achCreamSecondary)
                .padding(.horizontal, Tok.Space.lg)
                .padding(.vertical, Tok.Space.md)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: Tok.Space.md) {
                    ForEach(items) { card($0) }
                }
                .padding(.horizontal, Tok.Space.lg)
                .padding(.vertical, Tok.Space.md)
                .background(PromptTouches())
            }
        }
    }

    /// 一張小卡：貼紙、名字、拿到那天
    private func card(_ item: Achievement) -> some View {
        let date = book.unlockedAt(item.id)
        let fresh = book.isFresh(item.id)
        return Button { detail = item } label: {
            VStack(spacing: Tok.Space.xxs) {
                StickerView(item: item, got: date != nil, size: stickerSize)
                Text(Words.achShownTitle(item, got: date != nil))
                    .font(Tok.Font.headline)
                    .foregroundColor(Tok.Col.achCream)
                if let date {
                    Text(Words.achGotOnShort(date))
                        .font(Tok.Font.footnote)
                        .monospacedDigit()
                        .foregroundColor(Tok.Col.achCreamSecondary)
                }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Tok.Space.xs)
            .padding(.top, Tok.Space.sm)
            .padding(.bottom, Tok.Space.md)
            .frame(width: cardWidth)
            .background(Tok.Col.achCard, in: RoundedRectangle(cornerRadius: Tok.Shape.radiusMd))
            .overlay(alignment: .topTrailing) {
                if fresh {
                    AchievementNewTag()
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: Tok.Shape.radiusMd))
        }
        .buttonStyle(PressDim())
        .accessibilityLabel(Words.achSpoken(item, date: date))
        .accessibilityValue(fresh ? Words.achNewTag : "")
    }

    private var seeAll: some View {
        Button(action: onAll) {
            HStack(spacing: Tok.Space.md) {
                Image(systemName: "seal")
                    .font(Tok.Font.barIcon)
                    .foregroundColor(Tok.Col.achGlow)
                    .frame(width: Tok.Space.xl)
                    .accessibilityHidden(true)
                Text(Words.achSeeAll)
                    .font(Tok.Font.body)
                    .foregroundColor(Tok.Col.achCream)
                Spacer(minLength: Tok.Space.sm)
                Image(systemName: "chevron.right")
                    .font(Tok.Font.chevron)
                    .foregroundColor(Tok.Col.achCreamTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Tok.Space.lg)
            .frame(minHeight: Tok.Shape.rowMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressDim())
    }
}

/// 所有成就（設定 › 成就卡 › 所有成就；一次拿到好幾張時點上面那一條也到這裡）。
/// 頁面照茄記其他推進來的頁（奶油底、頁名大字）；上面一塊深茄紫寫拿到幾張和進度環，每一組的格子放在深茄紫底上（剪影是白的，要深底才看得出）
struct AchievementsPage: View {
    @ObservedObject var book: AchievementBook
    @State private var detail: Achievement?
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var scoreSize: CGFloat = Tok.Shape.achScore
    @ScaledMetric(relativeTo: .body) private var stickerSize: CGFloat = Tok.Shape.achGridSticker
    @ScaledMetric(relativeTo: .body) private var ringSize: CGFloat = Tok.Shape.achRing

    var body: some View {
        PageScaffold(title: Words.achievements) {
            VStack(alignment: .leading, spacing: Tok.Space.zero) {
                score
                ForEach(book.groups, id: \.title) { group in
                    section(group.title, group.items)
                }
                Text(Words.achFoot)
                    .font(Tok.Font.footnote)
                    .foregroundColor(Tok.Col.textSecondary)
                    .padding(.top, Tok.Space.lg)
                    .padding(.horizontal, Tok.Space.lg)
            }
            .background(PromptTouches())
        }
        .fullScreenCover(item: $detail) { AchievementDetail(book: book, item: $0) }
    }

    /// 上面那塊：大數字「5／16 張」和一圈進度
    private var score: some View {
        HStack(spacing: Tok.Space.lg) {
            HStack(alignment: .firstTextBaseline, spacing: Tok.Space.xs) {
                Text(verbatim: "\(book.count)")
                    .font(Tok.Font.achScore(scoreSize))
                    .foregroundColor(Tok.Col.achCream)
                Text(Words.achScoreTail(book.total))
                    .font(Tok.Font.headline)
                    .foregroundColor(Tok.Col.achCreamSecondary)
            }
            Spacer(minLength: Tok.Space.sm)
            AchievementRing(got: book.count, total: book.total)
                .frame(width: ringSize, height: ringSize)
        }
        .padding(Tok.Space.lg)
        .background(Tok.Col.achBackground, in: RoundedRectangle(cornerRadius: Tok.Shape.radiusLg))
        .padding(.top, Tok.Space.xl)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Words.achProgressVoice(book.count, book.total))
    }

    /// 一組：上面一行組名和拿到幾張（照設定頁的分組），下面深茄紫底的格子：兩欄，字放很大時改一欄
    private func section(_ title: String, _ items: [Achievement]) -> some View {
        let got = items.filter { book.isUnlocked($0.id) }.count
        return VStack(alignment: .leading, spacing: Tok.Space.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Tok.Space.sm) {
                Text(title)
                    .font(Tok.Font.footnote.weight(.semibold))
                    .foregroundColor(Tok.Col.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Tok.Space.sm)
                Text(Words.achGroupCount(got, items.count))
                    .font(Tok.Font.footnote)
                    .monospacedDigit()
                    .foregroundColor(Tok.Col.textSecondary)
                    .accessibilityLabel(Words.achProgressVoice(got, items.count))
            }
            .padding(.horizontal, Tok.Space.lg)
            grid(items)
                .padding(Tok.Space.md)
                .background(Tok.Col.achBackground, in: RoundedRectangle(cornerRadius: Tok.Shape.radiusLg))
        }
        .padding(.top, Tok.Space.xl)
    }

    @ViewBuilder private func grid(_ items: [Achievement]) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: Tok.Space.md) {
                ForEach(items) { tile($0) }
            }
        } else {
            Grid(horizontalSpacing: Tok.Space.md, verticalSpacing: Tok.Space.md) {
                ForEach(Self.pairs(items), id: \.self) { pair in
                    GridRow {
                        ForEach(pair) { tile($0) }
                    }
                }
            }
        }
    }

    /// 一格：貼紙、名字、怎麼拿到。條件不截斷，同一排兩格一樣高
    private func tile(_ item: Achievement) -> some View {
        let date = book.unlockedAt(item.id)
        let got = date != nil
        let fresh = book.isFresh(item.id)
        return Button { detail = item } label: {
            VStack(spacing: Tok.Space.xs) {
                StickerView(item: item, got: got, size: stickerSize)
                    .padding(.bottom, Tok.Space.xs)
                Text(Words.achShownTitle(item, got: got))
                    .font(Tok.Font.headline)
                    .foregroundColor(got ? Tok.Col.achCream : Tok.Col.achCreamSecondary)
                Text(Words.achShownDetail(item, got: got))
                    .font(Tok.Font.callout)
                    .foregroundColor(Tok.Col.achCreamSecondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Tok.Space.sm)
            .padding(.vertical, Tok.Space.md)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Tok.Col.achCard, in: RoundedRectangle(cornerRadius: Tok.Shape.radiusMd))
            .overlay(alignment: .topTrailing) {
                if fresh {
                    AchievementNewTag()
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: Tok.Shape.radiusMd))
        }
        .buttonStyle(PressDim())
        .accessibilityLabel(Words.achSpoken(item, date: date))
        .accessibilityValue(fresh ? Words.achNewTag : "")
    }

    /// 兩張一組（一排兩格）
    private static func pairs(_ items: [Achievement]) -> [[Achievement]] {
        stride(from: 0, to: items.count, by: 2).map { Array(items[$0 ..< min($0 + 2, items.count)]) }
    }
}

/// 成就頁上面那圈進度：淡紫走到拿到的比例，中間寫百分比
private struct AchievementRing: View {
    let got: Int
    let total: Int

    private var fraction: CGFloat {
        total == 0 ? Tok.Space.zero : CGFloat(got) / CGFloat(total)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Tok.Col.achRingTrack, lineWidth: Tok.Shape.achRingLine)
            Circle()
                .trim(from: Tok.Space.zero, to: fraction)
                .stroke(Tok.Col.achGlow, style: StrokeStyle(lineWidth: Tok.Shape.achRingLine, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(verbatim: "\(Int((fraction * 100).rounded()))%")
                .font(Tok.Font.footnote.weight(.bold))
                .monospacedDigit()
                .foregroundColor(Tok.Col.achCream)
                .minimumScaleFactor(Tok.Font.glyphShrink)
                .lineLimit(1)
        }
        .padding(Tok.Shape.achRingLine / 2)
        .accessibilityHidden(true)
    }
}
