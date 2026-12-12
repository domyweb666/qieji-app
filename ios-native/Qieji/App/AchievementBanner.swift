import SwiftUI
import UIKit

/// 拿到新貼紙時從上面滑下來的一條（2026-12-13 照豆鍵 AchievementBanner）：小貼紙＋「拿到新貼紙：名字」。
/// 好幾張一起拿到合成一條「拿到 3 張新貼紙」；又拿到新的就併進同一條、重新計時。5 秒自己收；不發通知、不蓋整頁。
/// 點了：一張就打開那張（貼上來），好幾張就去所有成就頁。
/// 根畫面最外層掛一個，只看著成就本（拿到時紙不用跟著重畫）
struct AchievementBanner: View {
    @ObservedObject var book: AchievementBook
    /// 一次拿到好幾張，點了去所有成就頁
    let onMany: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 只有一張時，點了打開的詳情
    @State private var detail: Achievement?

    var body: some View {
        ZStack(alignment: .top) {
            if !book.banner.isEmpty {
                strip(book.banner)
                    .padding(.horizontal, Tok.Space.lg)
                    .padding(.top, Tok.Space.xs)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .animation(reduceMotion ? Tok.Motion.fade : Tok.Motion.achBanner, value: book.bannerKey)
        // 滑下來、又併進新的一張：震一下，VoiceOver 唸出來
        .onChange(of: book.bannerKey) { key in
            guard !key.isEmpty else { return }
            Haptic.cheer()
            UIAccessibility.post(notification: .announcement, argument: Words.achBannerTitle(book.banner))
        }
        // 幾秒後自己收；又拿到新的（這條換了內容）就重新計時
        .task(id: book.bannerKey) {
            let key = book.bannerKey
            guard !key.isEmpty else { return }
            try? await Task.sleep(nanoseconds: UInt64(Tok.Timing.achBannerStay * 1_000_000_000))
            // 已經點掉、或併進了新的：這一趟不收
            guard !Task.isCancelled, book.bannerKey == key else { return }
            close()
        }
        .fullScreenCover(item: $detail) { AchievementDetail(book: book, item: $0) }
    }

    private func close() {
        withAnimation(reduceMotion ? Tok.Motion.fade : Tok.Motion.achBanner) { book.dismissBanner() }
    }

    /// 點了那一條：先收起來，一張就打開那張，好幾張就去所有成就頁
    private func open() {
        let tapped = book.banner
        close()
        KeyboardWatch.dismiss()
        if tapped.count == 1, let one = tapped.first {
            detail = one
        } else {
            onMany()
        }
    }

    private func hint(_ items: [Achievement]) -> String {
        items.count == 1 ? Words.achBannerOneHint : Words.achBannerManyHint
    }

    private func strip(_ items: [Achievement]) -> some View {
        Button(action: open) {
            HStack(spacing: Tok.Space.md) {
                if let first = items.first {
                    StickerView(item: first, got: true, size: Tok.Shape.achBannerSticker)
                        .rotationEffect(.degrees(Tok.Shape.achBannerTilt))
                }
                VStack(alignment: .leading, spacing: Tok.Space.xxs) {
                    Text(Words.achBannerTitle(items))
                        .font(Tok.Font.headline)
                        .foregroundColor(Tok.Col.achCream)
                    Text(hint(items))
                        .font(Tok.Font.footnote)
                        .foregroundColor(Tok.Col.achCreamSecondary)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Tok.Space.sm)
                Image(systemName: "chevron.right")
                    .font(Tok.Font.chevron)
                    .foregroundColor(Tok.Col.achCreamTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.leading, Tok.Space.sm)
            .padding(.trailing, Tok.Space.lg)
            .padding(.vertical, Tok.Space.sm)
            .background(Tok.Col.achBanner, in: RoundedRectangle(cornerRadius: Tok.Shape.achBannerRadius))
            .shadow(color: Tok.Col.achBannerShadow, radius: Tok.Shape.shadowRadius, x: 0, y: Tok.Shape.shadowY)
            .contentShape(RoundedRectangle(cornerRadius: Tok.Shape.achBannerRadius))
        }
        .buttonStyle(PressDim())
        .accessibilityLabel(Words.achBannerTitle(items))
        .accessibilityHint(hint(items))
    }
}
