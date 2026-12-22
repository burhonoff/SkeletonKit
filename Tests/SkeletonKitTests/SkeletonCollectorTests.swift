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
}
