import UIKit
import XCTest
@testable import SkeletonKit

private final class DecorationView: UICollectionReusableView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .yellow
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

private final class HeaderView: UICollectionReusableView {
    let title = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        title.text = "Header"
        title.frame = bounds
        title.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(title)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

@MainActor
final class CollectionLayoutTests: SkeletonTestCase {
    private static let decorationKind = "background"

    private func makeCollection(_ layout: UICollectionViewLayout) -> UICollectionView {
        let frame = CGRect(x: 0, y: 0, width: 320, height: 400)
        let collection = UICollectionView(frame: frame, collectionViewLayout: layout)
        container.addSubview(collection)
        return collection
    }

    /// Items are 200 x 100 with a gap of 20.
    private func makeSection() -> NSCollectionLayoutSection {
        let item = NSCollectionLayoutItem(layoutSize: NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1), heightDimension: .fractionalHeight(1)
        ))
        let size = NSCollectionLayoutSize(widthDimension: .absolute(200), heightDimension: .absolute(100))
        let section = NSCollectionLayoutSection(group: .horizontal(layoutSize: size, subitems: [item]))
        section.interGroupSpacing = 20
        return section
    }

    private func makeHeader() -> NSCollectionLayoutBoundarySupplementaryItem {
        NSCollectionLayoutBoundarySupplementaryItem(
            layoutSize: NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .absolute(30)),
            elementKind: UICollectionView.elementKindSectionHeader,
            alignment: .top
        )
    }

    private func matches(in collection: UICollectionView) -> [SkeletonCollector.Match] {
        SkeletonCollector(effectiveAlpha: { _ in 1 }).collect(in: collection)
    }

    /// Section backgrounds and separators are reusable views too, but they are not content.
    func testListLayoutGetsBlocksOnlyForCells() throws {
        guard #available(iOS 14.0, *) else { throw XCTSkip("List layouts need iOS 14") }
        let appearances: [UICollectionLayoutListConfiguration.Appearance] = [
            .plain, .grouped, .insetGrouped, .sidebar, .sidebarPlain
        ]
        for appearance in appearances {
            let collection = makeCollection(UICollectionViewCompositionalLayout.list(using: .init(appearance: appearance)))
            collection.showSkeleton(cell: TestCollectionCell.self, count: 3)
            let views = matches(in: collection).map(\.view)
            XCTAssertEqual(views.count, 3, "\(appearance)")
            XCTAssertTrue(views.allSatisfy { $0 is UIImageView }, "\(appearance)")
            collection.removeFromSuperview()
        }
    }

    func testDecorationViewStaysVisible() throws {
        let section = makeSection()
        section.decorationItems = [.background(elementKind: Self.decorationKind)]
        let layout = UICollectionViewCompositionalLayout(section: section)
        layout.register(DecorationView.self, forDecorationViewOfKind: Self.decorationKind)
        let collection = makeCollection(layout)
        collection.showSkeleton(cell: TestCollectionCell.self, count: 2)
        let decoration = try XCTUnwrap(collection.subviews.first { $0 is DecorationView })
        XCTAssertEqual(decoration.alpha, 1)
        XCTAssertEqual(matches(in: collection).count, 2)
    }

    /// UIKit puts the cells of such a section into a nested scroll view.
    func testHorizontallyScrollingSectionGetsBlocks() throws {
        let behaviors: [UICollectionLayoutSectionOrthogonalScrollingBehavior] = [.continuous, .groupPagingCentered]
        for behavior in behaviors {
            let section = makeSection()
            section.orthogonalScrollingBehavior = behavior
            section.boundarySupplementaryItems = [makeHeader()]
            let collection = makeCollection(UICollectionViewCompositionalLayout(section: section))
            collection.showSkeleton(sections: 1, header: HeaderView.self, cell: TestCollectionCell.self, items: 4)

            let cells = collection.visibleCells.compactMap { $0 as? TestCollectionCell }
            XCTAssertFalse(cells.isEmpty)
            XCTAssertTrue(cells.allSatisfy { $0.image.alpha == 0 })
            XCTAssertEqual(matches(in: collection).filter { $0.view is UILabel }.count, 1)
            XCTAssertGreaterThanOrEqual(maskBounds(of: collection).height, 100)

            collection.hideSkeleton(animated: false)
            XCTAssertTrue(cells.allSatisfy { $0.image.alpha == 1 })
            collection.removeFromSuperview()
        }
    }
}
