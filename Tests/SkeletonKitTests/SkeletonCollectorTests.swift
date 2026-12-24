import UIKit
import XCTest
@testable import SkeletonKit

@MainActor
final class SkeletonCollectorTests: XCTestCase {
    private let frame = CGRect(x: 0, y: 0, width: 50, height: 20)

    private func collect(_ root: UIView) -> [UIView] {
        SkeletonCollector().collect(in: root).map(\.view)
    }

    func testFindsAllLeafTypesInNestedContainers() {
        let root = UIView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        let nested = UIView(frame: root.bounds)
        root.addSubview(nested)
        let filled = UIView(frame: frame)
        filled.backgroundColor = .red
        let leaves = [
            UILabel(frame: frame), UIImageView(frame: frame), UIButton(frame: frame),
            UITextField(frame: frame), UITextView(frame: frame), filled
        ]
        leaves.forEach(nested.addSubview)
        XCTAssertEqual(collect(root), leaves)
    }

    func testSkipsContainersAndTransparentViews() {
        let root = UIView()
        root.backgroundColor = .white
        let transparent = UIView(frame: frame)
        let clear = UIView(frame: frame)
        clear.backgroundColor = .clear
        root.addSubview(transparent)
        root.addSubview(clear)
        XCTAssertTrue(collect(root).isEmpty)
    }

    func testSkipsHiddenTransparentAndIgnoredSubtrees() {
        let root = UIView()
        let configurations: [(UIView) -> Void] = [
            { $0.isHidden = true }, { $0.alpha = 0 }, { $0.skeleton.isIgnored = true }
        ]
        for configure in configurations {
            let parent = UIView(frame: frame)
            parent.addSubview(UILabel(frame: frame))
            configure(parent)
            root.addSubview(parent)
        }
        let visible = UILabel(frame: frame)
        root.addSubview(visible)
        XCTAssertEqual(collect(root), [visible])
    }

    func testFrameIsInRootCoordinates() {
        let root = UIView()
        let parent = UIView(frame: CGRect(x: 10, y: 20, width: 100, height: 100))
        parent.addSubview(UILabel(frame: CGRect(x: 5, y: 5, width: 50, height: 20)))
        root.addSubview(parent)
        XCTAssertEqual(
            SkeletonCollector().collect(in: root).first?.leaf.frame,
            CGRect(x: 15, y: 25, width: 50, height: 20)
        )
    }

    func testNaturalAlignmentFollowsLayoutDirection() {
        let root = UIView()
        let label = UILabel(frame: frame)
        label.semanticContentAttribute = .forceRightToLeft
        root.addSubview(label)
        guard case .text(let metrics)? = SkeletonCollector().collect(in: root).first?.leaf.content else {
            return XCTFail("Expected text")
        }
        XCTAssertEqual(metrics.horizontal, .right)
    }

    // MARK: - Container with an explicit shape

    private func makeCard(shape: SkeletonShape) -> UIView {
        let card = UIView(frame: CGRect(x: 10, y: 20, width: 200, height: 80))
        card.addSubview(UILabel(frame: frame))
        card.addSubview(UIImageView(frame: frame))
        card.skeleton.shape = shape
        return card
    }

    func testNestedContainerWithExplicitShapeIsOneBlock() {
        let shapes: [SkeletonShape] = [.rect, .rounded(16), .circle]
        for shape in shapes {
            let root = UIView()
            let card = makeCard(shape: shape)
            let label = UILabel(frame: frame)
            root.addSubview(card)
            root.addSubview(label)

            let matches = SkeletonCollector().collect(in: root)

            XCTAssertEqual(matches.map(\.view), [card, label])
            XCTAssertEqual(matches.first?.leaf.frame, card.frame)
            XCTAssertEqual(matches.first?.leaf.content, .block)
            XCTAssertEqual(matches.first?.leaf.shape, shape)
        }
    }

    func testRootContainerWithExplicitShapeIsOneBlock() {
        let card = makeCard(shape: .rounded(16))
        XCTAssertEqual(collect(card), [card])
    }

    func testContainerWithAutomaticShapeIsStillTraversed() {
        let card = makeCard(shape: .automatic)
        XCTAssertEqual(collect(card), card.subviews)
    }

    func testScrollViewWithExplicitShapeStaysContainer() {
        let scrollView = UIScrollView(frame: CGRect(x: 0, y: 0, width: 200, height: 200))
        scrollView.skeleton.shape = .rounded(16)
        let label = UILabel(frame: frame)
        scrollView.addSubview(label)
        XCTAssertTrue(collect(scrollView).contains(label))
        XCTAssertFalse(SkeletonCollector.isLeaf(scrollView))
        XCTAssertFalse(SkeletonCollector.isLeaf(UITableView().withShape(.rounded(16))))
        XCTAssertFalse(SkeletonCollector.isLeaf(
            UICollectionView(frame: .zero, collectionViewLayout: UICollectionViewFlowLayout()).withShape(.rounded(16))
        ))
    }
}

private extension UIView {
    func withShape(_ shape: SkeletonShape) -> Self {
        skeleton.shape = shape
        return self
    }
}
