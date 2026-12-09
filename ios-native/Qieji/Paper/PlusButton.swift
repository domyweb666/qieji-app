import SwiftUI

/// 右下角的茄紫 ＋（1.1 PageBar）：畫在根畫面、紙的外面，換紙時一直停在原地；鍵盤、輸入框、選單開著時淡出，跟鍵盤同一個時鐘
struct PlusButton: View {
    @ObservedObject var fab: Store.Fab
    @ObservedObject var switcher: SwitchModel
    let action: () -> Void

    var body: some View {
        let shown = fab.shown && !switcher.isOpen
        ZStack {
            if shown {
                Button(action: action) {
                    Image(systemName: "plus")
                        .font(Tok.Font.fabSymbol)
                        .foregroundColor(Tok.Col.fabIcon)
                        .frame(width: Tok.Shape.fab, height: Tok.Shape.fab)
                        .frost(Circle(), tint: Tok.Col.accent, interactive: true)
                }
                .buttonStyle(FrostPress())
                .accessibilityLabel(Words.addLine)
                .bigPeek(Words.addLine, symbol: "plus")
                .transition(.opacity)
            }
        }
        .animation(Tok.Motion.keyboard, value: shown)
        .padding(.trailing, Tok.Space.lg)
        .padding(.bottom, Tok.Space.sm)
    }
}
