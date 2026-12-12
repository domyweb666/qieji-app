import SwiftUI
import UIKit

// 成就頁與解鎖提示（2.2 改版第 7 項）。長相照蔬菜家族共用的成就元件（薯記 VeggieAchievements）：
// 上面「已解鎖 N / M」和進度條，下面分組的徽章；解鎖時從上面滑下來一條提示，三秒自己收，點一下也收。
// 資料與規則在 Core/Achievements.swift。

/// 一枚徽章：圓底＋圖示。沒解鎖是淡的，右下一把小鎖
struct AchievementBadge: View {
    let item: Achievement
    let on: Bool
    var size: CGFloat = Tok.Shape.achBadge
    var icon: Font = Tok.Font.achIcon

    var body: some View {
        ZStack {
            Circle()
                .fill(on ? Tok.Col.accent.opacity(Tok.Shape.achFillOn) : Tok.Col.textSecondary.opacity(Tok.Shape.achFillOff))
            Circle()
                .strokeBorder(
                    on ? Tok.Col.accent : Tok.Col.textSecondary.opacity(Tok.Shape.achRingOff),
                    lineWidth: on ? Tok.Shape.achRingOn : Tok.Shape.hairline
                )
            Image(systemName: on || !item.hidden ? item.icon : "questionmark")
                .font(icon)
                .foregroundColor(on ? Tok.Col.accent : Tok.Col.textSecondary)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            if !on {
                Image(systemName: "lock.fill")
                    .font(Tok.Font.achLock)
                    .foregroundColor(Tok.Col.textSecondary)
                    .padding(Tok.Shape.achLockPad)
                    .background(Tok.Col.surface, in: Circle())
            }
        }
        .accessibilityHidden(true)
    }
}

/// 設定 › 一般 › 成就
struct AchievementsPage: View {
    @ObservedObject var book: AchievementBook
    private let columns = [GridItem(.adaptive(minimum: Tok.Shape.achCellMin), spacing: Tok.Space.md, alignment: .top)]

    var body: some View {
        PageScaffold(title: Words.achievements) {
            header
            ForEach(book.groups, id: \.title) { group in
                VStack(alignment: .leading, spacing: Tok.Space.sm) {
                    Text(group.title)
                        .font(Tok.Font.footnote.weight(.semibold))
                        .foregroundColor(Tok.Col.textSecondary)
                        .padding(.leading, Tok.Space.lg)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: columns, alignment: .leading, spacing: Tok.Space.lg) {
                        ForEach(group.items) { cell($0) }
                    }
                    .padding(Tok.Space.lg)
                    .background(Tok.Col.surface)
                    .clipShape(RoundedRectangle(cornerRadius: Tok.Shape.radiusMd))
                }
                .padding(.top, Tok.Space.xl)
            }
            Text(Words.achFoot)
                .font(Tok.Font.footnote)
                .foregroundColor(Tok.Col.textSecondary)
                .padding(.top, Tok.Space.lg)
                .padding(.horizontal, Tok.Space.lg)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Tok.Space.md) {
            HStack(alignment: .firstTextBaseline) {
                Text(Words.achUnlockedLead)
                    .font(Tok.Font.callout)
                    .foregroundColor(Tok.Col.textSecondary)
                Spacer()
                Text(book.summary)
                    .font(Tok.Font.headline)
                    .monospacedDigit()
                    .foregroundColor(Tok.Col.textPrimary)
            }
            GeometryReader { box in
                ZStack(alignment: .leading) {
                    Capsule().fill(Tok.Col.textSecondary.opacity(Tok.Shape.achFillOff))
                    Capsule().fill(Tok.Col.accent)
                        .frame(width: book.total == 0 ? Tok.Space.zero : box.size.width * CGFloat(book.count) / CGFloat(book.total))
                }
            }
            .frame(height: Tok.Shape.achBar)
        }
        .padding(Tok.Space.lg)
        .background(Tok.Col.surface)
        .clipShape(RoundedRectangle(cornerRadius: Tok.Shape.radiusMd))
        .padding(.top, Tok.Space.xl)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Words.achProgressVoice(book.count, book.total))
    }

    private func cell(_ item: Achievement) -> some View {
        let on = book.isUnlocked(item.id)
        let secret = item.hidden && !on
        return VStack(spacing: Tok.Space.sm) {
            AchievementBadge(item: item, on: on)
            Text(secret ? Words.achSecretTitle : item.title)
                .font(Tok.Font.callout.weight(.semibold))
                .foregroundColor(on ? Tok.Col.textPrimary : Tok.Col.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(secret ? Words.achSecretDetail : item.detail)
                .font(Tok.Font.footnote)
                .foregroundColor(Tok.Col.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let day = book.unlockedAt(item.id) {
                Text(day.formatted(.dateTime.year().month().day()))
                    .font(Tok.Font.footnote)
                    .monospacedDigit()
                    .foregroundColor(Tok.Col.textSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(secret ? Words.achSecretVoice : Words.achCellVoice(item.title, item.detail, on: on))
    }
}

/// 解鎖提示：根畫面最外層掛一個，只看著成就本（解鎖時紙不用跟著重畫）
struct AchievementBanner: View {
    @ObservedObject var book: AchievementBook
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            if let item = book.banner {
                capsule(item)
                    .id(item.id) // 一個收掉接著下一個：當成新的一條，照樣滑進來、震一下
                    .padding(.horizontal, Tok.Space.lg)
                    .padding(.top, Tok.Space.xs)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    .onAppear {
                        Haptic.cheer()
                        UIAccessibility.post(notification: .announcement, argument: Words.achBannerVoice(item.title))
                    }
                    .task(id: item.id) {
                        try? await Task.sleep(nanoseconds: UInt64(Tok.Timing.achBannerStay * 1_000_000_000))
                        // 換成下一個、或已經點掉了：這一趟不收
                        guard !Task.isCancelled, book.banner?.id == item.id else { return }
                        close()
                    }
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .animation(reduceMotion ? Tok.Motion.fade : Tok.Motion.achBanner, value: book.banner?.id)
    }

    private func close() {
        withAnimation(reduceMotion ? Tok.Motion.fade : Tok.Motion.achBanner) { book.dismissBanner() }
    }

    private func capsule(_ item: Achievement) -> some View {
        Button { close() } label: {
            HStack(spacing: Tok.Space.md) {
                AchievementBadge(item: item, on: true, size: Tok.Shape.achBannerBadge, icon: Tok.Font.achBannerIcon)
                VStack(alignment: .leading, spacing: Tok.Space.xxs) {
                    Text(Words.achUnlocked)
                        .font(Tok.Font.footnote)
                        .foregroundColor(Tok.Col.textSecondary)
                    Text(item.title)
                        .font(Tok.Font.headline)
                        .foregroundColor(Tok.Col.textPrimary)
                }
                Spacer(minLength: Tok.Space.zero)
            }
            .padding(.horizontal, Tok.Space.lg)
            .padding(.vertical, Tok.Space.md)
            .frost(Capsule())
            .overlay(Capsule().strokeBorder(Tok.Col.accent.opacity(Tok.Shape.achBannerEdge), lineWidth: Tok.Shape.hairline))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Words.achBannerVoice(item.title))
        .accessibilityHint(Words.achBannerHint)
    }
}
