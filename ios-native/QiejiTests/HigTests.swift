@testable import Qieji
import UIKit
import XCTest

/// 2.2 HIG 補漏：付費頁的字用 App Store 給的價格、目錄磚唸「已上鎖」、分享面板的圓鈕跟著字級放大到 xxxLarge 為止
final class HigTests: XCTestCase {
    func testPriceLineUsesStorePrice() {
        XCTAssertEqual(FullCopy.priceLine(full: false, price: "NT$390", failed: false), "NT$390・一次付清，不是訂閱")
        XCTAssertEqual(FullCopy.buyLabel(busy: false, price: "NT$390", failed: false), "用 NT$390 解鎖")
        // 別區的價格照 App Store 給的字，不換成 NT$
        XCTAssertEqual(FullCopy.priceLine(full: false, price: "US$12.99", failed: false), "US$12.99・一次付清，不是訂閱")
        XCTAssertEqual(FullCopy.buyLabel(busy: false, price: "US$12.99", failed: false), "用 US$12.99 解鎖")
    }

    func testPriceFallbacks() {
        XCTAssertEqual(FullCopy.priceLine(full: false, price: nil, failed: true), Words.noPrice)
        XCTAssertEqual(FullCopy.priceLine(full: false, price: nil, failed: false), " ")
        XCTAssertEqual(FullCopy.priceLine(full: true, price: "NT$390", failed: false), Words.unlocked)
        XCTAssertEqual(FullCopy.buyLabel(busy: false, price: nil, failed: true), Words.tryAgain)
        XCTAssertEqual(FullCopy.buyLabel(busy: false, price: nil, failed: false), Words.readingPrice)
        XCTAssertEqual(FullCopy.buyLabel(busy: true, price: "NT$390", failed: false), Words.connecting)
    }

    func testTileVoiceSaysLocked() {
        var note = Note.blank(color: "purple", now: 0)
        XCTAssertEqual(DirModel.noteVoice(note), "\(Words.untitled)，紫色")
        note.locked = true
        XCTAssertEqual(DirModel.noteVoice(note), "\(Words.untitled)，已上鎖，紫色")
        note.title = "日記"
        note.pinned = true
        XCTAssertEqual(DirModel.noteVoice(note), "日記，已上鎖，紫色，已釘選")
    }

    func testShareRoundGrowsUpToXXXLarge() {
        func side(_ size: UIContentSizeCategory) -> CGFloat {
            Tok.Shape.shareRoundSide(UITraitCollection(preferredContentSizeCategory: size))
        }
        XCTAssertEqual(side(.large), Tok.Shape.shareRound, accuracy: 0.5)
        XCTAssertEqual(side(.small), Tok.Shape.shareRound, accuracy: 0.5) // 字調小也不小於 44
        XCTAssertGreaterThan(side(.extraExtraExtraLarge), side(.large))
        XCTAssertEqual(side(.accessibilityExtraExtraExtraLarge), side(.extraExtraExtraLarge), accuracy: 0.01)
    }

    func testShareTileFollowsTypeSize() {
        func tile(_ size: UIContentSizeCategory) -> CGFloat {
            Tok.Shape.shareScaled(Tok.Shape.shareTile, UITraitCollection(preferredContentSizeCategory: size))
        }
        XCTAssertEqual(tile(.large), Tok.Shape.shareTile, accuracy: 0.5)
        XCTAssertGreaterThan(tile(.extraExtraExtraLarge), tile(.large))
        XCTAssertEqual(tile(.accessibilityMedium), tile(.extraExtraExtraLarge), accuracy: 0.01)
    }
}
