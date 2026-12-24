import XCTest
import FoldCore
@testable import Film

/// Boxes are objects: in the pictures of the app none may go through another.
final class FilmTests: XCTestCase {
    /// Every third picture of the opening, shared out over the processor.
    func testNothingGoesThroughAnythingInTheOpening() {
        let n = Int(Opening.seconds * 20), lock = NSLock()
        nonisolated(unsafe) var bad: [String] = []
        DispatchQueue.concurrentPerform(iterations: n) { i in
            let t = Double(i) / 20, s = Touch.opening(t)
            let wrong = s.pairs.filter { $0.gap < 0 }.map { String(format: "%@ at %.2f s", $0.pair, t) } + (s.floor < -0.01 ? [String(format: "under the table at %.2f s", t)] : [])
            lock.lock(); bad += wrong; lock.unlock()
        }
        XCTAssertEqual(bad.sorted(), [])
    }
    /// When the camera stands still the lid is on the box and everything has arrived.
    func testTheOpeningComesToRest() {
        let end = Opening.scene(Opening.seconds), later = Opening.scene(Opening.seconds + 1)
        XCTAssertEqual(end.count, 7)
        for (a, b) in zip(end, later) { XCTAssertEqual((a.prop.at - b.prop.at).length, 0, accuracy: 0.05, a.name); XCTAssertEqual(a.prop.fold, b.prop.fold, accuracy: 0.001, a.name) }
    }
    /// What lies on something else touches it, everything else keeps its distance.
    func testTheBoxesOnTheAppStorePageStandFree() {
        for c in [Store.header, Store.search] { for p in Store.gaps(c) { XCTAssertGreaterThan(p.gap, ["box / lid", "large / round"].contains(p.pair) ? 0 : 4, c.name + ": " + p.pair) } }
    }
    func testTheGroupOfTheOfferStandsFree() {
        for p in Touch.pairs(Still.paid) { XCTAssertGreaterThan(p.gap, 4, p.pair) }
    }
}
