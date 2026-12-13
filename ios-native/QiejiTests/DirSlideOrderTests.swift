import Combine
@testable import Qieji
import SwiftUI
import XCTest

/// 目錄面板「只剩霧、面板卡在螢幕外」的根因（2026-12-13）：面板位置的狀態要「值改完才通知」。
/// 通知的那一刻畫面若當場重畫，讀到的必須已經是新值；@Published 是改之前就通知，會讀到舊值，之後不再畫
final class DirSlideOrderTests: XCTestCase {
    private var watch: AnyCancellable?

    override func tearDown() {
        watch = nil
        super.tearDown()
    }

    /// 通知的當下讀值，記下來
    private func seen(_ slide: DirSlide, _ read: @escaping (DirSlide) -> String, change: () -> Void) -> [String] {
        var got: [String] = []
        watch = slide.objectWillChange.sink { _ in got.append(read(slide)) }
        change()
        return got
    }

    func testProgressIsInPlaceWhenNotified() {
        let slide = DirSlide()
        let got = seen(slide, { "\($0.progress)" }, change: { slide.progress = 1 })
        XCTAssertEqual(got, ["1.0"])
    }

    func testFadingIsInPlaceWhenNotified() {
        let slide = DirSlide()
        let got = seen(slide, { "\($0.fading)" }, change: { slide.fading = true })
        XCTAssertEqual(got, ["true"])
    }

    func testPulledIsInPlaceWhenNotified() {
        let slide = DirSlide()
        let got = seen(slide, { "\($0.pulled)" }, change: { slide.pulled = 40 })
        XCTAssertEqual(got, ["40.0"])
    }

    /// 一樣的值不吵畫面（拉把手每一格都設，停著不動時不重畫）
    func testSameValueDoesNotNotify() {
        let slide = DirSlide()
        slide.progress = 1
        let got = seen(slide, { "\($0.progress)" }, change: { slide.progress = 1 })
        XCTAssertEqual(got, [])
    }

    /// 在 withAnimation 裡改（升起就是這樣）也一樣：通知時已經是新值
    func testInsideAnimationStillInPlace() {
        let slide = DirSlide()
        let got = seen(slide, { "\($0.progress)" }, change: {
            withAnimation(Tok.Motion.dirPanel) { slide.progress = 1 }
        })
        XCTAssertEqual(got, ["1.0"])
    }
}
