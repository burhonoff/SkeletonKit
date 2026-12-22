import UIKit
import XCTest
@testable import SkeletonKit

@MainActor
final class ListAdapterTests: SkeletonTestCase {
    private func makeTable(source: ListSource?, style: UITableView.Style = .plain) -> UITableView {
        let table = UITableView(frame: CGRect(x: 0, y: 0, width: 320, height: 400), style: style)
        table.dataSource = source
        table.delegate = source
        container.addSubview(table)
        return table
    }

    func testTableShowsPlaceholdersAndRestoresOriginals() {
        let source = ListSource()
        let table = makeTable(source: source)
        table.showSkeleton(cell: TestTableCell.self, count: 8)
        XCTAssertEqual(table.numberOfRows(inSection: 0), 8)
        XCTAssertEqual(overlays(in: table).count, 1)
        XCTAssertEqual(overlays(in: table).first?.frame, table.bounds)
        XCTAssertFalse(maskBounds(of: table).isNull)

        table.hideSkeleton(animated: false)
        XCTAssertTrue(table.dataSource === source)
        XCTAssertTrue(table.delegate === source)
        XCTAssertEqual(table.numberOfRows(inSection: 0), 1)
    }

    /// UIKit puts the cells of an inset grouped table into a wrapper view.
    func testEveryTableStyleGetsOneBlockPerRow() throws {
        for style in [UITableView.Style.plain, .grouped, .insetGrouped] {
            let table = makeTable(source: nil, style: style)
            table.showSkeleton(cell: TestTableCell.self, count: 3)
            let cell = try XCTUnwrap(table.cellForRow(at: IndexPath(row: 0, section: 0)) as? TestTableCell)
            XCTAssertEqual(cell.title.alpha, 0, "style \(style.rawValue)")
            XCTAssertFalse(maskBounds(of: table).isNull, "style \(style.rawValue)")
            let blocks = SkeletonCollector(effectiveAlpha: { _ in 1 }).collect(in: table)
            XCTAssertEqual(blocks.count, 3, "style \(style.rawValue)")

            table.hideSkeleton(animated: false)
            XCTAssertEqual(cell.title.alpha, 1, "style \(style.rawValue)")
            table.removeFromSuperview()
        }
    }

    func testEmptySelfSizingCellsKeepTextHeight() throws {
        let table = makeTable(source: nil)
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        let cell = try XCTUnwrap(table.cellForRow(at: IndexPath(row: 0, section: 0)) as? TestTableCell)
        XCTAssertGreaterThan(cell.bounds.height, 32 + 15)
        XCTAssertEqual(cell.title.alpha, 0)
        // 3 single-line labels: exactly one block per row, no separators or cell backgrounds.
        XCTAssertEqual(SkeletonCollector(effectiveAlpha: { _ in 1 }).collect(in: table).count, 3)
    }

    func testListContentIsHiddenFromVoiceOverAndRestored() throws {
        let table = makeTable(source: nil)
        let header = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 40))
        table.tableHeaderView = header
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        XCTAssertTrue(header.accessibilityElementsHidden)
        XCTAssertTrue(table.visibleCells.allSatisfy(\.accessibilityElementsHidden))
        XCTAssertEqual(overlays(in: table).first?.accessibilityElementsHidden, false)
        table.hideSkeleton(animated: false)
        XCTAssertFalse(header.accessibilityElementsHidden)
    }

    func testPrefetchingIsPausedAndRestored() {
        let source = ListSource()
        let table = makeTable(source: source)
        table.prefetchDataSource = source
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        XCTAssertNil(table.prefetchDataSource)
        table.hideSkeleton(animated: false)
        XCTAssertTrue(table.prefetchDataSource === source)
    }

    func testBackgroundLabelIsHiddenButPlainBackgroundIsNot() {
        let table = makeTable(source: nil)
        let label = UILabel()
        label.text = "No data"
        table.backgroundView = label
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        XCTAssertEqual(label.alpha, 0)
        table.hideSkeleton(animated: false)
        XCTAssertEqual(label.alpha, 1)

        let plain = UIView()
        plain.backgroundColor = .red
        table.backgroundView = plain
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        XCTAssertEqual(plain.alpha, 1)
    }

    func testTableShownBeforeEnteringWindow() {
        let table = UITableView(frame: CGRect(x: 0, y: 0, width: 320, height: 400))
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        container.addSubview(table)
        container.layoutIfNeeded()
        XCTAssertEqual(table.alpha, 1)
        XCTAssertEqual(overlays(in: table).count, 1)
        XCTAssertFalse(maskBounds(of: table).isNull)
    }

    func testEmptyScrollViewIsNotLeaf() {
        let scroll = UIScrollView()
        scroll.backgroundColor = .red
        XCTAssertFalse(SkeletonCollector.isLeaf(scroll))
        XCTAssertTrue(SkeletonCollector.isLeaf(UITextView()))
    }

    func testSourceAssignedDuringSkeletonIsKept() {
        let original = ListSource()
        let replacement = ListSource()
        let table = makeTable(source: original)
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        table.dataSource = replacement
        table.hideSkeleton(animated: false)
        XCTAssertTrue(table.dataSource === replacement)
        XCTAssertTrue(table.delegate === original)
    }

    func testRepeatedListShowKeepsOriginalsAndUsesNewCount() {
        let source = ListSource()
        let table = makeTable(source: source)
        table.showSkeleton(cell: TestTableCell.self, count: 3)
        table.showSkeleton(cell: TestTableCell.self, count: 5)
        XCTAssertEqual(table.numberOfRows(inSection: 0), 5)
        XCTAssertEqual(overlays(in: table).count, 1)
        table.hideSkeleton(animated: false)
        XCTAssertTrue(table.dataSource === source)
    }

    func testOverlayFollowsScrollOffset() {
        let table = makeTable(source: nil)
        table.showSkeleton(cell: TestTableCell.self, count: 50)
        let size = table.contentSize.height
        table.contentOffset.y = 200
        container.layoutIfNeeded()
        XCTAssertEqual(overlays(in: table).first?.frame, table.bounds)
        XCTAssertLessThan(maskBounds(of: table).minY, 60)
        XCTAssertGreaterThan(size, 400)
    }

    func testScrollViewKeepsManualContentSize() {
        let scroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        scroll.contentSize = CGSize(width: 300, height: 900)
        scroll.addSubview(UILabel(frame: CGRect(x: 0, y: 0, width: 100, height: 20)))
        container.addSubview(scroll)
        scroll.showSkeleton()
        container.layoutIfNeeded()
        XCTAssertEqual(scroll.contentSize, CGSize(width: 300, height: 900))
        scroll.hideSkeleton(animated: false)
        container.layoutIfNeeded()
        XCTAssertEqual(scroll.contentSize, CGSize(width: 300, height: 900))
    }

    func testCollectionWithHeaderShowsPlaceholdersAndRestoresOriginals() {
        let source = ListSource()
        let layout = UICollectionViewFlowLayout()
        layout.headerReferenceSize = CGSize(width: 320, height: 30)
        let collection = UICollectionView(
            frame: CGRect(x: 0, y: 0, width: 320, height: 400), collectionViewLayout: layout
        )
        collection.dataSource = source
        collection.delegate = source
        container.addSubview(collection)

        collection.showSkeleton(cell: TestCollectionCell.self, count: 4)
        XCTAssertEqual(collection.numberOfItems(inSection: 0), 4)
        XCTAssertEqual(collection.visibleCells.count, 4)
        XCTAssertFalse(maskBounds(of: collection).isNull)

        collection.hideSkeleton(animated: false)
        XCTAssertTrue(collection.dataSource === source)
        XCTAssertTrue(collection.delegate === source)
        XCTAssertEqual(collection.numberOfItems(inSection: 0), 0)
    }

    func testTableAndAdapterDoNotLeak() {
        weak var weakTable: UITableView?
        weak var weakAdapter: AnyObject?
        autoreleasepool {
            let table = makeTable(source: nil)
            table.showSkeleton(cell: TestTableCell.self, count: 3)
            weakAdapter = table.dataSource
            XCTAssertNotNil(weakAdapter)
            weakTable = table
            table.removeFromSuperview()
        }
        // UIKit may keep the table alive until the end of the current run loop pass.
        let deadline = Date().addingTimeInterval(2)
        while weakTable != nil, Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertNil(weakTable)
        XCTAssertNil(weakAdapter)
    }
}
