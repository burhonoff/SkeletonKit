import UIKit
import XCTest
@testable import SkeletonKit

private final class TestTableHeader: UITableViewHeaderFooterView {
    let card = UIView()

    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)
        card.skeleton.shape = .rounded(10)
        card.frame = contentView.bounds
        card.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(card)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

private final class TestCollectionHeader: UICollectionReusableView {
    let title = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        title.frame = bounds
        addSubview(title)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

@MainActor
final class SectionsTests: SkeletonTestCase {
    private func makeTable(style: UITableView.Style = .plain) -> UITableView {
        let table = UITableView(frame: CGRect(x: 0, y: 0, width: 320, height: 640), style: style)
        table.sectionHeaderHeight = 36
        container.addSubview(table)
        return table
    }

    private func blockCount(in view: UIView) -> Int {
        SkeletonCollector(effectiveAlpha: { _ in 1 }).collect(in: view).count
    }

    func testTableShowsHeaderAndRowsInEverySection() throws {
        for style in [UITableView.Style.plain, .grouped, .insetGrouped] {
            let source = ListSource()
            let table = makeTable(style: style)
            table.dataSource = source
            table.delegate = source
            table.showSkeleton(sections: 3, header: TestTableHeader.self, cell: TestTableCell.self, rows: 2)
            XCTAssertEqual(table.numberOfSections, 3)
            XCTAssertEqual((0..<3).map(table.numberOfRows(inSection:)), [2, 2, 2])
            let header = try XCTUnwrap(table.headerView(forSection: 1) as? TestTableHeader)
            XCTAssertEqual(header.bounds.height, 36, accuracy: 0.5)
            XCTAssertEqual(header.card.alpha, 0)
            XCTAssertEqual(blockCount(in: table), 3 + 6, "style \(style.rawValue)")

            table.hideSkeleton(animated: false)
            XCTAssertEqual(header.card.alpha, 1)
            XCTAssertTrue(table.dataSource === source)
            XCTAssertTrue(table.delegate === source)
            XCTAssertEqual(table.numberOfSections, 1)
            table.removeFromSuperview()
        }
    }

    func testTableSectionsWithoutHeader() {
        let table = makeTable()
        table.showSkeleton(sections: 2, cell: TestTableCell.self, rows: 2)
        XCTAssertEqual(table.numberOfSections, 2)
        XCTAssertNil(table.headerView(forSection: 0))
        XCTAssertEqual(blockCount(in: table), 4)
    }

    func testRepeatedShowReplacesSections() {
        let table = makeTable()
        table.showSkeleton(sections: 3, header: TestTableHeader.self, cell: TestTableCell.self, rows: 2)
        table.showSkeleton(cell: TestTableCell.self, count: 5)
        XCTAssertEqual(table.numberOfSections, 1)
        XCTAssertNil(table.headerView(forSection: 0))
        table.hideSkeleton(animated: false)
        XCTAssertNil(table.dataSource)
    }

    func testNegativeNumbersShowNothing() {
        let table = makeTable()
        table.showSkeleton(sections: -1, cell: TestTableCell.self, rows: -1)
        XCTAssertEqual(table.numberOfSections, 0)
    }

    func testCollectionShowsHeaderAndItemsInEverySection() throws {
        let layout = UICollectionViewFlowLayout()
        layout.itemSize = CGSize(width: 100, height: 50)
        layout.headerReferenceSize = CGSize(width: 320, height: 30)
        let collection = UICollectionView(
            frame: CGRect(x: 0, y: 0, width: 320, height: 640), collectionViewLayout: layout
        )
        container.addSubview(collection)
        collection.showSkeleton(sections: 2, header: TestCollectionHeader.self, cell: TestCollectionCell.self, items: 3)
        XCTAssertEqual(collection.numberOfSections, 2)
        XCTAssertEqual(collection.visibleCells.count, 6)
        let header = try XCTUnwrap(collection.supplementaryView(
            forElementKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: 1)
        ) as? TestCollectionHeader)
        XCTAssertEqual(header.title.alpha, 0)
        XCTAssertEqual(blockCount(in: collection), 2 + 6)
        collection.hideSkeleton(animated: false)
        XCTAssertEqual(header.title.alpha, 1)
    }

    // MARK: Initial offset

    private func makeDetachedTable() -> UITableView {
        let table = UITableView(frame: CGRect(x: 0, y: 0, width: 320, height: 400))
        table.contentInset.top = 15
        table.contentOffset = .zero
        table.showSkeleton(cell: TestTableCell.self, count: 40)
        return table
    }

    func testLongListShownBeforeWindowStartsBelowContentInset() {
        for behavior in [UIScrollView.ContentInsetAdjustmentBehavior.never, .always] {
            let table = makeDetachedTable()
            table.contentInsetAdjustmentBehavior = behavior
            container.addSubview(table)
            container.layoutIfNeeded()
            XCTAssertGreaterThanOrEqual(table.adjustedContentInset.top, 15)
            XCTAssertEqual(table.contentOffset.y, -table.adjustedContentInset.top)
            table.hideSkeleton(animated: false)
            XCTAssertEqual(table.contentOffset.y, -table.adjustedContentInset.top)
            table.removeFromSuperview()
        }
    }

    func testOffsetSetByAppIsKept() {
        let table = makeDetachedTable()
        table.contentInsetAdjustmentBehavior = .never
        table.contentOffset.y = 50
        container.addSubview(table)
        container.layoutIfNeeded()
        XCTAssertEqual(table.contentOffset.y, 50)
    }
}
