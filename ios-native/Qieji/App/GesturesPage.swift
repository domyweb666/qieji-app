import SwiftUI

/// 設定「手勢」那一頁的對照：左邊動作、右邊手勢（2.2 第 6 項）
enum GestureGuide {
    struct Pair: Equatable {
        let act: String
        let how: String
    }

    static let pairs = [
        Pair(act: "劃掉", how: "往右滑"),
        Pair(act: "刪掉", how: "往左滑"),
        Pair(act: "改字", how: "點一下"),
        Pair(act: "更多動作", how: "按住"),
        Pair(act: "排順序", how: "拖右邊的小點點"),
        Pair(act: "換一張", how: "點左上的名字"),
    ]
}

/// 「手勢」（2.2 第 6 項，從設定「支援」推進來）：純字對照，紙上不留說明字，要看的人自己來這裡找。
/// 最下面可以再拿一張「從這裡開始」（教學紙刪了就沒地方再看）
struct GesturesPage: View {
    @ObservedObject var store: Store

    var body: some View {
        PageScaffold(title: Words.gestures) {
            PageGroup {
                ForEach(Array(GestureGuide.pairs.enumerated()), id: \.element.act) { index, pair in
                    PageRow(first: index == 0, action: nil, lead: {
                        Text(pair.act).font(Tok.Font.body).foregroundColor(Tok.Col.textPrimary)
                    }, trail: {
                        Text(pair.how)
                            .font(Tok.Font.body)
                            .foregroundColor(Tok.Col.textSecondary)
                            .multilineTextAlignment(.trailing)
                    })
                    .accessibilityElement(children: .combine)
                }
            }
            PageGroup {
                PageRow(first: true, action: { store.giveTutorial() }, lead: {
                    Text(Words.tutorialAgain).font(Tok.Font.body).foregroundColor(Tok.Col.textPrimary)
                }, trail: { EmptyView() })
            }
        }
    }
}
