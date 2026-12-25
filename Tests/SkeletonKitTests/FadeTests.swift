import UIKit
import XCTest
@testable import SkeletonKit

@MainActor
final class FadeTests: SkeletonTestCase {
    private let source = ListSource()

    private func wait(_ time: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(time))
    }

    private func makeTable() -> UITableView {
        let table = UITableView(frame: CGRect(x: 0, y: 0, width: 300, height: 400))
        table.dataSource = source
        container.addSubview(table)
        return table
    }

    private func assertFadesOut(in host: UIView, line: UInt = #line, hide: () -> Void) {
        wait(0.4)
        hide()
        wait(0.1)
        let opacity = overlays(in: host).first?.layer.presentation()?.opacity ?? -1
        XCTAssertGreaterThan(opacity, 0, line: line)
        XCTAssertLessThan(opacity, 1, line: line)
        wait(0.5)
        XCTAssertTrue(overlays(in: host).isEmpty, line: line)
    }

    func testTableFadesOutAboveReloadedRows() {
        let table = makeTable()
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        assertFadesOut(in: table) {
            table.hideSkeleton()
            table.reloadData()
            table.layoutIfNeeded()
            let overlay = table.subviews.firstIndex { $0 is SkeletonOverlayView } ?? -1
            let cell = table.subviews.lastIndex { $0 is UITableViewCell && !$0.isHidden } ?? .max
            XCTAssertGreaterThan(overlay, cell)
        }
    }

    func testCollectionFadesOut() {
        let collection = UICollectionView(
            frame: CGRect(x: 0, y: 0, width: 300, height: 100), collectionViewLayout: UICollectionViewFlowLayout()
        )
        collection.dataSource = source
        container.addSubview(collection)
        collection.showSkeleton(cell: TestCollectionCell.self, count: 3)
        assertFadesOut(in: collection) { collection.hideSkeleton() }
    }

    func testLabelFadesOut() {
        let label = makeLabel("Text", frame: CGRect(x: 0, y: 0, width: 100, height: 20), in: container)
        label.showSkeleton()
        assertFadesOut(in: container) { label.hideSkeleton() }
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

    func testHideCancelsListFadeIn() {
        let table = makeTable()
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        table.hideSkeleton()
        XCTAssertNil(table.layer.animation(forKey: kCATransition))
    }

    func testLabelFadesInAndHideCancelsIt() {
        let label = makeLabel("Text", frame: CGRect(x: 0, y: 0, width: 100, height: 20), in: container)
        wait(0.1)
        label.showSkeleton()
        wait(0.1)
        let opacity = overlays(in: container).first?.layer.presentation()?.opacity ?? -1
        XCTAssertGreaterThan(opacity, 0)
        XCTAssertLessThan(opacity, 1)
        label.hideSkeleton()
        XCTAssertNil(label.layer.animation(forKey: SkeletonSession.fadeInKey))
        XCTAssertEqual(label.alpha, 1)
    }

    func testShowWithoutAnimation() {
        let table = makeTable()
        table.showSkeleton(cell: TestTableCell.self, count: 3, animated: false)
        XCTAssertNil(table.layer.animation(forKey: kCATransition))
    }
}
