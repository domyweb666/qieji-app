import SwiftUI
import UIKit

/// 畫面底下的一條提示（刪掉一行、搬走一行、清掉劃掉的行…），幾秒後自己收，可以按復原。全 app 一種（2.2 第 4 項）：
/// - 紙上看得到 ＋：跟 ＋ 同一排，右緣停在 ＋ 左邊 12，不重疊
/// - 目錄開著：浮在頁點上方 12（以前會蓋住頁點）
/// - 其他（打字中、推進來的頁）：照舊在 ＋ 那排上面
struct ToastBar: View {
    let store: Store
    @ObservedObject var toasts: Store.Toasts
    @ObservedObject var fab: Store.Fab
    let onPaper: Bool // 紙在最上面（沒有推進設定、最近刪除）

    static func now() -> Double {
        ProcessInfo.processInfo.systemUptime
    }

    var body: some View {
        GeometryReader { box in
            ZStack {
                if let toast = toasts.now {
                    ToastCapsule(store: store, toast: toast)
                        .id(toast.id)
                        .frame(maxWidth: .infinity, alignment: toast.undo == nil ? .center : .leading)
                        .padding(.leading, Tok.Space.gutter)
                        .padding(.trailing, trailing)
                        .padding(.bottom, bottom(box))
                        .transition(.opacity)
                }
            }
            .frame(width: box.size.width, height: box.size.height, alignment: .bottom)
        }
        .animation(Tok.Motion.fade, value: toasts.now?.id)
        .animation(Tok.Motion.dirPanel, value: toasts.dirFloor)
    }

    private var besidePlus: Bool {
        onPaper && toasts.dirFloor == nil && fab.shown
    }

    /// 右邊留多少：＋ 的位置照 PlusButton（右 16、直徑 52），再空 12
    private var trailing: CGFloat {
        besidePlus ? Tok.Space.lg + Tok.Shape.fab + Tok.Shape.toastGap : Tok.Space.gutter
    }

    private func bottom(_ box: GeometryProxy) -> CGFloat {
        if onPaper, let floor = toasts.dirFloor {
            return max(Tok.Space.zero, box.frame(in: .global).maxY - floor)
        }
        // 跟 ＋ 中線對齊（＋ 離底 8、直徑 52；提示條高 44，字變大往上長）
        return besidePlus ? Tok.Space.sm + (Tok.Shape.fab - Tok.Shape.hitMin) / 2 : Tok.Shape.fab + Tok.Space.xl
    }
}

/// 一條提示本身。每條自己一份（換一條就重來）：停多久、手指按著、VoiceOver 焦點
private struct ToastCapsule: View {
    let store: Store
    let toast: Store.Toast
    @State private var clock: ToastClock
    @State private var pressing = false
    @State private var heard = false // VoiceOver 焦點來過
    @AccessibilityFocusState private var focus: Part?
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private enum Part: Hashable {
        case words, undo
    }

    private struct StayKey: Equatable {
        var held: Bool
        var waits: Bool
    }

    init(store: Store, toast: Store.Toast) {
        self.store = store
        self.toast = toast
        _clock = State(initialValue: ToastClock(undo: toast.undo != nil, at: ToastBar.now()))
    }

    var body: some View {
        capsule
            .onAppear { UIAccessibility.post(notification: .announcement, argument: toast.spoken ?? toast.text) }
            .onChange(of: focus) { now in voiceMoved(now) }
            .task(id: StayKey(held: pressing, waits: waits)) { await stay() }
    }

    @ViewBuilder private var capsule: some View {
        if let undo = toast.undo {
            rich(undo)
                .frost(Capsule())
                // 手指在提示條上（包括按著復原）不計時；跟復原鈕同時收，不搶它的點
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in press(true) }
                        .onEnded { _ in press(false) }
                )
                .accessibilityElement(children: .contain)
        } else {
            // 不帶復原的照舊：字長了換行、不收觸控
            Text(toast.text)
                .font(Tok.Font.callout)
                .foregroundColor(Tok.Col.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Tok.Space.lg)
                .padding(.vertical, Tok.Space.md)
                .frost(Capsule())
        }
    }

    /// 小方磚、字（放不下換短的那句）、細直線、復原（自己一塊 44×44）
    private func rich(_ undo: @escaping () -> Void) -> some View {
        HStack(spacing: Tok.Space.zero) {
            if let tint = toast.tint {
                RoundedRectangle(cornerRadius: Tok.Shape.toastTileRadius, style: .continuous)
                    .fill(Tok.note(tint).dot)
                    .frame(width: Tok.Shape.toastTile, height: Tok.Shape.toastTile)
                    .padding(.trailing, Tok.Space.sm)
                    .accessibilityHidden(true)
            }
            ViewThatFits(in: .horizontal) {
                ForEach(toast.fits, id: \.self) { line in
                    Text(line).lineLimit(1)
                }
            }
            .font(Tok.Font.callout)
            .foregroundColor(Tok.Col.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, Tok.Space.md)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(toast.spoken ?? toast.text)
            .accessibilityFocused($focus, equals: .words)
            Rectangle()
                .fill(Tok.Col.menuSep)
                .frame(width: Tok.Shape.hairline, height: Tok.Shape.toastSepHeight)
                .accessibilityHidden(true)
            Button {
                undo()
                store.toast = nil
            } label: {
                Text(Words.undo)
                    .font(Tok.Font.calloutStrong)
                    .foregroundColor(Tok.Col.accent)
                    .fixedSize()
                    .padding(.horizontal, Tok.Space.xs)
                    .frame(minWidth: Tok.Shape.hitMin, minHeight: Tok.Shape.hitMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressDim())
            .accessibilityFocused($focus, equals: .undo)
        }
        .padding(.leading, Tok.Space.lg)
        .frame(minHeight: Tok.Shape.hitMin)
    }

    private var waits: Bool {
        ToastClock.waits(undo: toast.undo != nil, voiceOver: voiceOver)
    }

    /// 停到時間就收。手指按著、VoiceOver 等焦點時不收；放開了接著算剩下的
    private func stay() async {
        guard !waits, !clock.held else { return }
        let left = clock.left(at: ToastBar.now())
        try? await Task.sleep(nanoseconds: UInt64(left * 1_000_000_000))
        guard !Task.isCancelled else { return }
        hide()
    }

    private func press(_ down: Bool) {
        guard down != pressing else { return }
        let now = ToastBar.now()
        if down {
            clock.hold(at: now)
        } else {
            clock.release(at: now)
        }
        pressing = down
    }

    /// VoiceOver 開著：帶復原的不自己收，焦點來過又離開了才收
    private func voiceMoved(_ now: Part?) {
        if now != nil {
            heard = true
            return
        }
        guard heard, waits else { return }
        hide()
    }

    private func hide() {
        if store.toast?.id == toast.id {
            store.toast = nil
        }
    }
}
