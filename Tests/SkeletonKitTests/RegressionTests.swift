import UIKit
import XCTest
@testable import SkeletonKit

private final class CountingAnimator: SkeletonAnimator {
    private(set) var isRunning = false

    func start(on layer: CAGradientLayer, isRightToLeft: Bool) { isRunning = true }
    func stop(on layer: CAGradientLayer) { isRunning = false }
}

/// A card shown as one block; only its two labels give it a height.
private final class CardCell: UITableViewCell {
    let card = UIView()
    let labels = [UILabel(), UILabel()]

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        card.skeleton.shape = .rounded(16)
        let stack = UIStackView(arrangedSubviews: labels)
        stack.axis = .vertical
        contentView.addSubview(card)
        card.addSubview(stack)
        for (view, parent) in [(card, contentView), (stack, card)] {
            view.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                view.topAnchor.constraint(equalTo: parent.topAnchor, constant: 10),
                view.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: 10),
                view.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -10),
                view.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -10)
            ])
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

private final class IgnoredButtonCell: UITableViewCell {
    let button = UIButton(frame: CGRect(x: 0, y: 0, width: 300, height: 40))

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        button.skeleton.isIgnored = true
        contentView.addSubview(button)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

private final class PrefixLabel: UILabel {
    override var text: String? {
        get { super.text }
        set { super.text = newValue.map { "ID: " + $0 } }
    }
}

/// Gives every subview an equal share of its height.
private final class ManualColumn: UIView {
    override func layoutSubviews() {
        super.layoutSubviews()
        let height = bounds.height / CGFloat(max(1, subviews.count))
        for (index, view) in subviews.enumerated() {
            view.frame = CGRect(x: 0, y: CGFloat(index) * height, width: bounds.width, height: height)
        }
    }
}

@MainActor
final class RegressionTests: SkeletonTestCase {
    private let labelFrame = CGRect(x: 10, y: 10, width: 200, height: 20)

    // MARK: Custom animator

    func testAnimatorStopsAfterAnimatedHide() {
        let animator = CountingAnimator()
        Skeleton.appearance.animation = .custom(animator)
        let root = makeRoot()
        let label = makeLabel("A", frame: labelFrame, in: root)
        for view in [root, label] {
            view.showSkeleton()
            XCTAssertTrue(animator.isRunning)
            view.hideSkeleton()
            RunLoop.main.run(until: Date().addingTimeInterval(0.5))
            XCTAssertFalse(animator.isRunning)
        }
    }

    func testAnimatorStopsWhenRootDies() {
        let animator = CountingAnimator()
        Skeleton.appearance.animation = .custom(animator)
        autoreleasepool {
            let root = makeRoot()
            root.showSkeleton()
            root.removeFromSuperview()
        }
        XCTAssertFalse(animator.isRunning)
    }

    // MARK: State

    func testViewMovedOutOfDeadRootIsRestored() {
        let other = makeRoot()
        let label = UILabel(frame: labelFrame)
        autoreleasepool {
            let root = makeRoot()
            root.addSubview(label)
            root.showSkeleton()
            other.addSubview(label)
            root.removeFromSuperview()
        }
        XCTAssertEqual(label.alpha, 1)
        XCTAssertNil(label.text)
    }

    func testEmptyCardWithExplicitShapeKeepsTextHeight() throws {
        let table = UITableView(frame: CGRect(x: 0, y: 0, width: 320, height: 400))
        container.addSubview(table)
        table.showSkeleton(cell: CardCell.self, count: 2)
        let cell = try XCTUnwrap(table.cellForRow(at: IndexPath(row: 0, section: 0)) as? CardCell)
        XCTAssertGreaterThan(cell.card.bounds.height, 20 + 2 * 15)
        table.hideSkeleton(animated: false)
        XCTAssertTrue(cell.labels.allSatisfy { $0.text == nil })
        XCTAssertEqual(cell.card.alpha, 1)
    }

    // MARK: Touches

    func testIgnoredButtonReceivesTouches() {
        let root = makeRoot()
        let button = UIButton(frame: labelFrame)
        button.skeleton.isIgnored = true
        root.addSubview(button)
        let covered = UIButton(frame: labelFrame.offsetBy(dx: 0, dy: 50))
        root.addSubview(covered)
        root.showSkeleton()
        XCTAssertTrue(root.hitTest(CGPoint(x: 20, y: 20), with: nil) === button)
        XCTAssertTrue(root.hitTest(CGPoint(x: 20, y: 70), with: nil) is SkeletonOverlayView)
        button.isHidden = true
        XCTAssertTrue(root.hitTest(CGPoint(x: 20, y: 20), with: nil) is SkeletonOverlayView)
    }

    func testIgnoredRootStillBlocksTouches() {
        let root = makeRoot()
        root.skeleton.isIgnored = true
        root.showSkeleton()
        XCTAssertTrue(root.hitTest(CGPoint(x: 20, y: 20), with: nil) is SkeletonOverlayView)
    }

    /// A placeholder cell has no data, so its button must not fire.
    func testIgnoredButtonInPlaceholderCellIsBlocked() {
        let table = UITableView(frame: CGRect(x: 0, y: 0, width: 320, height: 400))
        table.rowHeight = 44
        container.addSubview(table)
        table.showSkeleton(cell: IgnoredButtonCell.self, count: 2)
        XCTAssertTrue(table.hitTest(CGPoint(x: 20, y: 20), with: nil) is SkeletonOverlayView)
    }

    // MARK: Nested skeletons

    /// Refreshing the outer skeleton for each inner one made the cost quadratic.
    func testOuterSkeletonIsRefreshedOncePerLayoutPass() {
        final class CountingView: UIView {
            var hitCount = 0
            override var backgroundColor: UIColor? {
                get { hitCount += 1; return super.backgroundColor }
                set { super.backgroundColor = newValue }
            }
        }
        let outer = makeRoot()
        let probe = CountingView(frame: CGRect(x: 0, y: 380, width: 10, height: 10))
        outer.addSubview(probe)
        let cards = (0..<20).map { index -> UIView in
            let card = UIView(frame: CGRect(x: 0, y: index * 15, width: 300, height: 15))
            outer.addSubview(card)
            _ = makeLabel("A", frame: CGRect(x: 0, y: 0, width: 100, height: 14), in: card)
            return card
        }
        outer.showSkeleton()
        container.layoutIfNeeded()

        probe.hitCount = 0
        outer.setNeedsLayout()
        outer.showSkeleton()
        container.layoutIfNeeded()
        let readsPerRefresh = probe.hitCount
        XCTAssertGreaterThan(readsPerRefresh, 0)

        probe.hitCount = 0
        cards.forEach { $0.showSkeleton() }
        container.layoutIfNeeded()
        XCTAssertLessThanOrEqual(probe.hitCount, readsPerRefresh * 2)
        XCTAssertTrue(cards.allSatisfy { $0.subviews.first?.alpha == 0 })
        XCTAssertTrue(maskBounds(of: outer).isNull)

        probe.hitCount = 0
        cards.forEach { $0.hideSkeleton(animated: false) }
        container.layoutIfNeeded()
        XCTAssertLessThanOrEqual(probe.hitCount, readsPerRefresh * 2)
        XCTAssertTrue(cards.allSatisfy { $0.subviews.first?.alpha == 0 })
        XCTAssertFalse(maskBounds(of: outer).isNull)

        outer.hideSkeleton(animated: false)
        XCTAssertTrue(cards.allSatisfy { $0.subviews.first?.alpha == 1 })
    }

    // MARK: Drawing

    func testBlockIsCutByRoundedCard() throws {
        guard #available(iOS 16.0, *) else { throw XCTSkip("Path intersection needs iOS 16") }
        let root = makeRoot()
        let card = UIView(frame: CGRect(x: 20, y: 20, width: 200, height: 100))
        card.clipsToBounds = true
        card.layer.cornerRadius = 24
        card.layer.maskedCorners = [.layerMinXMinYCorner]
        card.addSubview(UIImageView(frame: CGRect(x: 0, y: 0, width: 200, height: 60)))
        root.addSubview(card)
        root.showSkeleton()
        let path = try XCTUnwrap(root.skeletonSession?.overlay.maskLayer.path)
        XCTAssertFalse(path.contains(CGPoint(x: 24, y: 24)), "rounded corner")
        XCTAssertTrue(path.contains(CGPoint(x: 216, y: 24)), "square corner")
        XCTAssertTrue(path.contains(CGPoint(x: 120, y: 50)))
    }

    func testOverlayFollowsTransformOfLeafRoot() throws {
        let root = makeRoot()
        let label = makeLabel("A", frame: CGRect(x: 50, y: 50, width: 100, height: 20), in: root)
        label.transform = CGAffineTransform(rotationAngle: 0.3).scaledBy(x: 2, y: 2)
        label.showSkeleton()
        root.layoutIfNeeded()
        let overlay = try XCTUnwrap(overlays(in: root).first)
        XCTAssertEqual(overlay.frame.width, label.frame.width, accuracy: 0.1)
        XCTAssertEqual(overlay.frame.midY, label.frame.midY, accuracy: 0.1)
        XCTAssertEqual(maskBounds(of: label).width, 100, accuracy: 0.1)
    }

    func testScrollIndicatorsAndRefreshControlAreNotBlocks() {
        let scrollView = UIScrollView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        scrollView.contentSize = CGSize(width: 300, height: 900)
        scrollView.refreshControl = UIRefreshControl()
        container.addSubview(scrollView)
        let label = makeLabel("A", frame: labelFrame, in: scrollView)
        scrollView.layoutIfNeeded()
        scrollView.flashScrollIndicators()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        XCTAssertEqual(SkeletonCollector().collect(in: scrollView).map(\.view), [label])
    }

    /// The way around described in the README.
    func testSkeletonOnSuperviewLeavesManualLayoutAlone() {
        let parent = makeRoot()
        let column = ManualColumn(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        let label = makeLabel("A", frame: .zero, in: column)
        parent.addSubview(column)
        parent.showSkeleton()
        container.layoutIfNeeded()
        XCTAssertEqual(label.frame, column.bounds)
        XCTAssertEqual(label.alpha, 0)
    }

    // MARK: Text and animations of the app

    func testLabelThatChangesTextInSetterIsRestored() {
        let root = makeRoot()
        let label = PrefixLabel(frame: labelFrame)
        root.addSubview(label)
        root.showSkeleton()
        root.showSkeleton()
        root.hideSkeleton(animated: false)
        XCTAssertNil(label.text)
    }

    func testTransitionOfAppIsKept() throws {
        let root = makeRoot()
        root.showSkeleton(animated: false)
        let transition = CATransition()
        transition.type = .push
        root.layer.add(transition, forKey: nil)
        root.hideSkeleton(animated: false)
        let running = try XCTUnwrap(root.layer.animation(forKey: kCATransition) as? CATransition)
        XCTAssertEqual(running.type, .push)
    }

    func testRepeatedShowDoesNotRestartAnimation() throws {
        let root = makeRoot()
        root.showSkeleton()
        CATransaction.flush()
        let layer = try XCTUnwrap(root.skeletonSession?.overlay.gradientLayer)
        let key = try XCTUnwrap(layer.animationKeys()?.first)
        let start = try XCTUnwrap(layer.animation(forKey: key)).beginTime
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        root.showSkeleton()
        CATransaction.flush()
        XCTAssertEqual(try XCTUnwrap(layer.animation(forKey: key)).beginTime, start)
    }
}
