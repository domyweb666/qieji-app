import SwiftUI
import UIKit

// 成就畫面共用的小零件（2026-12-13 照豆鍵 App/Achievements/AchievementStyle.swift）：貼紙、剪影、膠囊、「新」、小紅點。
// 顏色、數字在 Design/TokensAchievements.swift，字在 Design/WordsAchievements.swift。

extension Achievement {
    /// 貼紙圖放進來了沒（Assets.xcassets/Stickers/<id>，圖另外在畫）。還沒有的先用 SF Symbol 頂著，畫面不會空一塊
    var hasSticker: Bool {
        UIImage(named: sticker) != nil
    }
}

/// 貼紙圖本身。template＝壓成單色（剪影、反光的遮罩用）
struct StickerArt: View {
    let item: Achievement
    var template = false

    var body: some View {
        if item.hasSticker {
            Image(item.sticker)
                .renderingMode(template ? .template : .original)
                .resizable()
                .scaledToFit()
        } else if template {
            // 備用：圖還沒放進來。SF Symbol 本來就是單色，顏色由外面給（剪影、遮罩）
            symbol
        } else {
            symbol.foregroundColor(Tok.Col.achGlow) // 拿到的染淡紫
        }
    }

    private var symbol: some View {
        Image(systemName: item.icon)
            .resizable()
            .scaledToFit()
            .padding(Tok.Space.md)
    }
}

/// 一張貼紙。拿到的是原圖；沒拿到的是同一張圖壓成半透明白剪影（白邊的輪廓還在），秘密的疊一個問號。
/// 圖不給語音朗讀，名字和狀態由外面那一層唸
struct StickerView: View {
    let item: Achievement
    let got: Bool
    let size: CGFloat

    var body: some View {
        ZStack {
            if got {
                StickerArt(item: item)
                    .shadow(
                        color: Tok.Col.achStickerShadow,
                        radius: size * Tok.Shape.achStickerShadowRatio, x: 0, y: size * Tok.Shape.achStickerShadowDrop
                    )
            } else {
                StickerArt(item: item, template: true)
                    .foregroundColor(Tok.Col.achSilhouette.opacity(item.hidden ? Tok.Shape.achSilhouetteSecret : Tok.Shape.achSilhouette))
                if item.hidden {
                    Text(verbatim: "?")
                        .font(Tok.Font.achMark(size))
                        .foregroundColor(Tok.Col.achCream.opacity(Tok.Shape.achMarkFade))
                        .offset(y: size * Tok.Shape.achMarkLift)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// 淡紫框的小膠囊：詳情頁的日期
struct AchievementPill: View {
    let text: String
    var color = Tok.Col.achGlow

    var body: some View {
        Text(text)
            .font(Tok.Font.achPill)
            .monospacedDigit()
            .foregroundColor(color)
            .padding(.horizontal, Tok.Space.md)
            .padding(.vertical, Tok.Space.xs)
            .overlay(Capsule().strokeBorder(color, lineWidth: Tok.Shape.pillBorder))
    }
}

/// 卡片右上角的「新」（拿到了還沒點開看過）
struct AchievementNewTag: View {
    var body: some View {
        Text(Words.achNewTag)
            .font(Tok.Font.achTag)
            .foregroundColor(Tok.Col.achOnGlow)
            .padding(.horizontal, Tok.Space.sm)
            .padding(.vertical, Tok.Space.xxs)
            .background(Tok.Col.achGlow, in: Capsule())
            .padding(Tok.Space.sm)
            .accessibilityHidden(true)
    }
}

/// 深底上的主要按鈕：淡紫實心（詳情頁的「關閉」）
struct AchievementButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Tok.Font.headline)
            .multilineTextAlignment(.center)
            .foregroundColor(Tok.Col.achOnGlow)
            .padding(.horizontal, Tok.Space.lg)
            .padding(.vertical, Tok.Space.sm)
            .frame(maxWidth: .infinity, minHeight: Tok.Shape.rowMin)
            .background(Tok.Col.achGlow, in: Capsule())
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? Tok.Motion.pressDim : 1)
    }
}

/// 設定入口（紙的 ⋯、目錄的「設定」）右上角的小紅點：拿到新貼紙就亮，進設定看到成就卡就消。
/// 只看著成就本：亮、滅只重畫這一點，紙和目錄不跟著重算
struct AchievementDotMark: ViewModifier {
    @ObservedObject var book: AchievementBook

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .topTrailing) {
                if book.dot {
                    Circle()
                        .fill(Tok.Col.achDot)
                        .frame(width: Tok.Shape.achDot, height: Tok.Shape.achDot)
                        .overlay(Circle().stroke(Tok.Col.surface, lineWidth: Tok.Shape.achDotEdge))
                        .padding(Tok.Shape.achDotInset)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityValue(book.dot ? Words.achDotVoice : "")
    }
}

/// 同一個小紅點跟在字後面（目錄最下面的「設定」那一列）。一樣只看著成就本
struct AchievementDotInline: View {
    @ObservedObject var book: AchievementBook

    var body: some View {
        if book.dot {
            Circle()
                .fill(Tok.Col.achDot)
                .frame(width: Tok.Shape.achDot, height: Tok.Shape.achDot)
                .accessibilityLabel(Words.achDotVoice)
        }
    }
}

extension View {
    /// 掛上設定入口的小紅點（見 AchievementDotMark）
    func achievementDot(_ book: AchievementBook) -> some View {
        modifier(AchievementDotMark(book: book))
    }
}
