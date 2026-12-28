import UIKit
import XCTest
@testable import SkeletonKit

@MainActor
final class FadeTests: SkeletonTestCase {
    private let source = ListSource()

    private func wait(_ time: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(time))
    }

    /// Stops the clock of the layers: a machine that stalls must not run past the animation.
    private func freezeClock() {
        let layer = container.layer
        let now = layer.convertTime(CACurrentMediaTime(), from: nil)
        layer.speed = 0
        layer.timeOffset = now
        CATransaction.flush()
    }

    /// Commits the animations just added and moves the frozen clock to the middle of the fade.
    private func advanceToMiddleOfFade() {
        CATransaction.flush()
        container.layer.timeOffset += SkeletonOverlayView.fadeDuration / 2
        CATransaction.flush()
    }

    private func resumeClock() {
        container.layer.speed = 1
        container.layer.timeOffset = 0
        CATransaction.flush()
    }

    private func makeTable() -> UITableView {
        let table = UITableView(frame: CGRect(x: 0, y: 0, width: 300, height: 400))
        table.dataSource = source
        container.addSubview(table)
        return table
    }

    /// The whole list fades, so the overlay itself must be gone at once.
    private func assertCrossFades(_ list: UIView, line: UInt = #line) {
        XCTAssertNotNil(list.layer.animation(forKey: kCATransition), line: line)
        XCTAssertTrue(overlays(in: list).isEmpty, line: line)
    }

    func testTableCrossFadesOut() {
        let table = makeTable()
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        wait(0.4)
        table.hideSkeleton()
        table.reloadData()
        assertCrossFades(table)
    }

    func testCollectionCrossFadesOut() {
        let collection = UICollectionView(
            frame: CGRect(x: 0, y: 0, width: 300, height: 100), collectionViewLayout: UICollectionViewFlowLayout()
        )
        collection.dataSource = source
        container.addSubview(collection)
        collection.showSkeleton(cell: TestCollectionCell.self, count: 3)
        wait(0.4)
        collection.hideSkeleton()
        assertCrossFades(collection)
    }

    func testContainerCrossFadesOut() {
        let root = makeRoot()
        _ = makeLabel("Text", frame: CGRect(x: 0, y: 0, width: 100, height: 20), in: root)
        root.showSkeleton()
        wait(0.4)
        root.hideSkeleton()
        assertCrossFades(root)
    }

    func testLabelAndBlocksFadeTowardsEachOther() {
        let label = makeLabel("Text", frame: CGRect(x: 0, y: 0, width: 100, height: 20), in: container)
        label.showSkeleton()
        wait(0.4)
        freezeClock()
        label.hideSkeleton()
        advanceToMiddleOfFade()
        for layer in [label.layer, overlays(in: container).first?.layer] {
            let opacity = layer?.presentation()?.opacity ?? -1
            XCTAssertGreaterThan(opacity, 0)
            XCTAssertLessThan(opacity, 1)
        }
        resumeClock()
        let deadline = Date().addingTimeInterval(5)
        while !overlays(in: container).isEmpty, Date() < deadline { wait(0.05) }
        XCTAssertTrue(overlays(in: container).isEmpty)
        XCTAssertEqual(label.layer.presentation()?.opacity, 1)
    }

    func testHideWithoutAnimationRemovesOverlayAtOnce() {
        let table = makeTable()
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        table.hideSkeleton(animated: false)
        XCTAssertTrue(overlays(in: table).isEmpty)
    }

    func testListFadesInOnlyOnFirstShow() {
        let table = makeTable()
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        XCTAssertNotNil(table.layer.animation(forKey: kCATransition))
        table.layer.removeAllAnimations()
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        XCTAssertNil(table.layer.animation(forKey: kCATransition))
    }

    func testHideWithoutAnimationCancelsListFadeIn() {
        let table = makeTable()
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        table.hideSkeleton(animated: false)
        XCTAssertNil(table.layer.animation(forKey: kCATransition))
    }

    func testLabelFadesInAndHideCancelsIt() {
        let label = makeLabel("Text", frame: CGRect(x: 0, y: 0, width: 100, height: 20), in: container)
        wait(0.1)
        freezeClock()
        label.showSkeleton()
        advanceToMiddleOfFade()
        let opacity = overlays(in: container).first?.layer.presentation()?.opacity ?? -1
        XCTAssertGreaterThan(opacity, 0)
        XCTAssertLessThan(opacity, 1)
        resumeClock()
        label.hideSkeleton(animated: false)
        XCTAssertNil(label.layer.animation(forKey: SkeletonSession.fadeKey))
        XCTAssertEqual(label.alpha, 1)
    }

    func testShowWithoutAnimation() {
        let table = makeTable()
        table.showSkeleton(cell: TestTableCell.self, count: 3, animated: false)
        XCTAssertNil(table.layer.animation(forKey: kCATransition))
    }
}
