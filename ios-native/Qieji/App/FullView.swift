import SwiftUI

/// 「茄記完整版」付費頁（照 1.1 full.tsx）：從下面升起、一次展開到全高、往下拉可以關。
/// 從哪裡來：設定那列、沒買時的 iCloud 開關、鎖住的小工具與控制中心「記一行」（qieji://full）。付完或關掉都回原本的地方。
/// 七種狀態：平常／讀不到價格／購買中／買好了／付款失敗／使用者取消（安靜）／恢復找不到。訊息寫在按鈕上面那一行，不另外跳框。
/// 2.2：價格那句、購買鈕、恢復購買／先不用釘在底部玻璃列（safeAreaInset），功能清單在上面捲；高度照舊全高、不放插圖。
/// 不做：倒數、限時、晚出現的關閉鍵、預先選好、羞辱式拒絕。價格用 App Store 傳回來的字，不寫死。
struct FullView: View {
    @ObservedObject var shop: Purchases
    @ObservedObject var store: Store
    let close: () -> Void
    @State private var message = ""
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct Feat {
        let icon: String
        let name: String
        let sub: String
    }

    private static let feats = [
        Feat(icon: "icloud", name: "iCloud 同步", sub: "換手機、刪掉重裝，紙都會回來"),
        Feat(icon: "square.grid.2x2", name: "主畫面和鎖定畫面小工具", sub: "不用打開 app，也看得到上次那張紙"),
        Feat(icon: "square.and.pencil", name: "控制中心「記一行」", sub: "在任何畫面按一下，就能開始記"),
        Feat(icon: "photo", name: "封面圖", sub: "紙的頂部放一張圖，目錄的磚也換成它"),
        Feat(icon: "lock", name: "個別上鎖", sub: "挑幾張鎖起來，打開要 Face ID"),
        Feat(icon: "doc.text", name: "記事本", sub: "不分行，一整頁照你的意思寫"),
        Feat(icon: "textformat.size", name: "紙上的字級", sub: "小、標準、大、特大"),
        Feat(icon: "plus.circle", name: "之後新增的完整版功能", sub: "也都包含，不用再付"),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: Tok.Space.zero) {
                HStack {
                    Button(action: close) {
                        Image(systemName: "xmark")
                            .font(Tok.Font.barIcon)
                            .foregroundColor(Tok.Col.textPrimary)
                            .frame(width: Tok.Shape.hitMin, height: Tok.Shape.hitMin)
                            .frost(Circle(), interactive: true)
                    }
                    .buttonStyle(FrostPress())
                    .accessibilityLabel(Words.close)
                    .bigPeek(Words.close, symbol: "xmark")
                    Spacer()
                    Text(Words.fullName)
                        .font(Tok.Font.headline)
                        .foregroundColor(Tok.Col.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Color.clear.frame(width: Tok.Shape.hitMin, height: Tok.Shape.hitMin)
                }
                if big {
                    priceText.padding(.top, Tok.Space.xs)
                }
                VStack(alignment: .leading, spacing: Tok.Space.md) {
                    ForEach(FullView.feats, id: \.name) { feat in
                        HStack(spacing: Tok.Space.md) {
                            Image(systemName: feat.icon)
                                .font(Tok.Font.featIcon)
                                .foregroundColor(Tok.Col.textSecondary)
                                .frame(width: Tok.Shape.hitMin)
                            VStack(alignment: .leading, spacing: Tok.Space.xxs) {
                                Text(feat.name).font(Tok.Font.headline).foregroundColor(Tok.Col.textPrimary)
                                Text(feat.sub).font(Tok.Font.callout).foregroundColor(Tok.Col.textSecondary)
                            }
                        }
                        .frame(minHeight: Tok.Shape.hitMin)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, Tok.Space.lg)
                Text(Words.familyShare)
                    .font(Tok.Font.footnote)
                    .foregroundColor(Tok.Col.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, Tok.Space.lg)
                if big, !shop.full {
                    restoreButton.padding(.top, Tok.Space.lg)
                }
            }
            .padding(.horizontal, Tok.Space.gutter)
            .padding(.top, Tok.Space.lg)
            .padding(.bottom, Tok.Space.lg)
        }
        .background(Tok.Col.surface.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: Tok.Space.zero) { bar }
        .onAppear { shop.loadPrice() }
    }

    /// 字級放到最大那幾級：底列只留兩顆鈕（按鈕優先），價格那句和「恢復購買」回到上面捲的內容裡，底列才不會吃掉半個畫面
    private var big: Bool {
        typeSize.isAccessibilitySize
    }

    /// 釘在底部的玻璃列（2.2 HIG 補漏）：價格那句、茄紫購買鈕、恢復購買／先不用。功能清單在上面捲，大字級也不用捲就按得到
    private var bar: some View {
        VStack(spacing: Tok.Space.sm) {
            if !message.isEmpty {
                Text(message)
                    .font(Tok.Font.callout)
                    .foregroundColor(Tok.Col.textPrimary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            if !big {
                priceText
            }
            actions
        }
        .padding(.horizontal, Tok.Space.gutter)
        .padding(.top, Tok.Space.md)
        .padding(.bottom, Tok.Space.sm)
        .frame(maxWidth: .infinity)
        .background(Color.clear.frost(Rectangle()).ignoresSafeArea(edges: .bottom))
    }

    private var priceText: some View {
        Text(FullCopy.priceLine(full: shop.full, price: shop.price, failed: shop.priceFailed))
            .font(Tok.Font.callout)
            .foregroundColor(Tok.Col.textSecondary)
            .multilineTextAlignment(.center)
    }

    @ViewBuilder private var actions: some View {
        if shop.full {
            bigButton(Words.done, action: close)
        } else {
            bigButton(FullCopy.buyLabel(busy: shop.busy, price: shop.price, failed: shop.priceFailed)) { Task { await buy() } }
                .disabled(shop.busy)
                .opacity(shop.busy ? Tok.Motion.pressDim : 1)
            if big {
                plainButton(Words.notNow, action: close)
            } else {
                HStack(spacing: Tok.Space.zero) {
                    restoreButton
                    plainButton(Words.notNow, action: close)
                }
            }
        }
    }

    private var restoreButton: some View {
        plainButton(Words.restorePurchase) { Task { await restore() } }
            .disabled(shop.busy)
    }

    private func bigButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(Tok.Font.headline)
                .foregroundColor(Tok.Col.fabIcon)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: Tok.Shape.hitMin + Tok.Space.md)
                .padding(.horizontal, Tok.Space.lg)
                .background(RoundedRectangle(cornerRadius: Tok.Shape.radiusMd).fill(Tok.Col.accent))
        }
        .buttonStyle(PressDim())
    }

    private func plainButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(Tok.Font.body)
                .foregroundColor(Tok.Col.textPrimary)
                .frame(maxWidth: .infinity, minHeight: Tok.Shape.hitMin)
        }
        .buttonStyle(PressDim())
    }

    private func buy() async {
        message = ""
        // 沒看到價格不准付錢：點了是再讀一次
        guard shop.price != nil else {
            shop.loadPrice()
            return
        }
        switch await shop.buy() {
        case .ok:
            close()
            store.toast = Store.Toast(text: Words.unlockedToast)
        case .cancel, .busy:
            break // 取消不是錯誤
        case .pending:
            message = "這筆購買在等核准。核准之後，茄記會自己解鎖"
        case .unconfirmed:
            message = "付款完成了，但還沒收到 Apple 的確認。等一下按「恢復購買」"
        case .unverified:
            message = "Apple 傳回的購買記錄驗不過，先當作沒買。有被扣款的話，等一下按「恢復購買」"
        case .offline:
            message = "沒有扣款。連不上 App Store，等一下再試一次"
        case .blocked:
            message = "沒有扣款。這台手機的「螢幕使用時間」關掉了 App 內購買"
        case .fail:
            message = "沒有扣款。等一下再試一次"
        }
    }

    private func restore() async {
        message = ""
        switch await shop.restore() {
        case .ok:
            close()
            store.toast = Store.Toast(text: Words.unlockedToast)
        case .cancel, .busy:
            break
        case .none:
            message = "這個 Apple 帳號沒有買過\(Words.fullName)"
        case .unverified:
            message = "Apple 傳回的購買記錄驗不過，先當作沒買"
        case .offline:
            message = "連不上 App Store，等一下再試一次"
        }
    }
}

/// 付費頁上的價格那句、購買鈕上的字。價格一定用 App Store 傳回來的字（Purchases.price＝product.displayPrice），沒拿到才用備用字
enum FullCopy {
    static func priceLine(full: Bool, price: String?, failed: Bool) -> String {
        if full {
            return Words.unlocked
        }
        if let price {
            return Words.priceOnce(price)
        }
        return failed ? Words.noPrice : " " // 還在讀：先佔一行，讀到了不會往下推
    }

    static func buyLabel(busy: Bool, price: String?, failed: Bool) -> String {
        if busy {
            return Words.connecting
        }
        if let price {
            return Words.unlockWith(price)
        }
        return failed ? Words.tryAgain : Words.readingPrice
    }
}
