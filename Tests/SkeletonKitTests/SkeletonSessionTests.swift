import UIKit
import XCTest
@testable import SkeletonKit

@MainActor
final class SkeletonSessionTests: SkeletonTestCase {
    private let labelFrame = CGRect(x: 10, y: 10, width: 200, height: 20)

    // MARK: Show and hide

    func testRepeatedShowKeepsOneOverlayAndOneGradient() {
        let root = makeRoot()
        _ = makeLabel("A", frame: labelFrame, in: root)
        _ = makeLabel("B", frame: labelFrame.offsetBy(dx: 0, dy: 40), in: root)
        root.showSkeleton()
        root.showSkeleton()
        XCTAssertEqual(overlays(in: root).count, 1)
        XCTAssertEqual(overlays(in: root).first?.layer.sublayers?.filter { $0 is CAGradientLayer }.count, 1)
    }

    func testShowDuringFadeOutRemovesOldOverlay() {
        let root = makeRoot()
        _ = makeLabel("A", frame: labelFrame, in: root)
        root.showSkeleton()
        root.hideSkeleton(animated: true)
        root.showSkeleton()
        XCTAssertEqual(overlays(in: root).count, 1)
        XCTAssertTrue(root.isSkeletonActive)
    }

    func testHideWithoutSkeletonIsSafe() {
        let root = makeRoot()
        root.hideSkeleton()
        XCTAssertFalse(root.isSkeletonActive)
    }

    func testStateIsRestored() {
        let root = makeRoot()
        let label = makeLabel("Text", frame: labelFrame, in: root)
        label.alpha = 0.5
        let empty = makeLabel(nil, frame: .zero, in: root)
        let element = UIView()
        root.accessibilityElements = [element]
        root.isAccessibilityElement = true

        root.showSkeleton()
        XCTAssertEqual(label.alpha, 0)
        XCTAssertFalse(root.isAccessibilityElement)
        XCTAssertTrue(root.accessibilityElements?.first as? UIView === overlays(in: root).first)
        root.showSkeleton()
        root.hideSkeleton(animated: false)

        XCTAssertEqual(label.alpha, 0.5)
        XCTAssertEqual(empty.alpha, 1)
        XCTAssertNil(empty.text)
        XCTAssertTrue(root.isAccessibilityElement)
        XCTAssertTrue(root.accessibilityElements?.first as? UIView === element)
        XCTAssertTrue(overlays(in: root).isEmpty)
    }

    func testValuesSetByAppDuringSkeletonAreKept() {
        let root = makeRoot()
        let label = makeLabel(nil, frame: labelFrame, in: root)
        root.showSkeleton()
        label.text = "Loaded"
        label.alpha = 0.25
        root.hideSkeleton(animated: false)
        XCTAssertEqual(label.text, "Loaded")
        XCTAssertEqual(label.alpha, 0.25)
    }

    func testIgnoredViewStaysVisible() {
        let root = makeRoot()
        let label = makeLabel("A", frame: labelFrame, in: root)
        label.skeleton.isIgnored = true
        root.showSkeleton()
        XCTAssertEqual(label.alpha, 1)
        XCTAssertTrue(maskBounds(of: root).isNull)
    }

    func testLeafRootKeepsOverlayVisible() {
        let root = makeRoot()
        let label = makeLabel("A", frame: labelFrame, in: root)
        label.showSkeleton()
        XCTAssertEqual(label.alpha, 0)
        XCTAssertEqual(overlays(in: root).count, 1)
        XCTAssertEqual(overlays(in: root).first?.frame, label.frame)
        label.hideSkeleton(animated: false)
        XCTAssertEqual(label.alpha, 1)
        XCTAssertTrue(overlays(in: root).isEmpty)
    }

    func testCardWithExplicitShapeInStackShownBeforeLayout() {
        let cards = [UIView(), UIView()]
        let labels = cards.map { card -> UILabel in
            card.skeleton.shape = .rounded(16)
            return makeLabel("A", frame: labelFrame, in: card)
        }
        let stack = UIStackView(arrangedSubviews: cards)
        stack.distribution = .fillEqually
        cards.forEach { $0.showSkeleton() }

        stack.frame = CGRect(x: 0, y: 0, width: 300, height: 80)
        container.addSubview(stack)
        container.layoutIfNeeded()

        XCTAssertEqual(stack.arrangedSubviews, cards)
        XCTAssertEqual(overlays(in: stack).map(\.frame), cards.map(\.frame))
        for card in cards {
            XCTAssertEqual(card.alpha, 0)
            XCTAssertEqual(maskBounds(of: card), CGRect(x: 0, y: 0, width: 150, height: 80))
        }

        cards.forEach { $0.hideSkeleton(animated: false) }
        XCTAssertEqual(cards.map(\.alpha), [1, 1])
        XCTAssertEqual(labels.map(\.alpha), [1, 1])
        XCTAssertTrue(overlays(in: stack).isEmpty)
    }

    func testLeafRootShownBeforeEnteringHierarchy() {
        let label = UILabel(frame: labelFrame)
        label.text = "A"
        label.showSkeleton()
        let root = makeRoot()
        root.addSubview(label)
        container.layoutIfNeeded()
        XCTAssertEqual(label.alpha, 0)
        XCTAssertEqual(overlays(in: root).count, 1)
    }

    func testOverlayBesideLeafRootFollowsHidden() {
        let root = makeRoot()
        let label = makeLabel("A", frame: labelFrame, in: root)
        label.showSkeleton()
        label.isHidden = true
        XCTAssertEqual(overlays(in: root).first?.isHidden, true)
        label.isHidden = false
        XCTAssertEqual(overlays(in: root).first?.isHidden, false)
    }

    func testOverlayBesideLeafRootFollowsReparenting() {
        let first = makeRoot()
        let second = makeRoot()
        let label = makeLabel("A", frame: labelFrame, in: first)
        label.showSkeleton()
        label.removeFromSuperview()
        container.layoutIfNeeded()
        XCTAssertTrue(overlays(in: first).isEmpty)
        second.addSubview(label)
        container.layoutIfNeeded()
        XCTAssertEqual(overlays(in: second).count, 1)
        XCTAssertEqual(label.alpha, 0)
        label.hideSkeleton(animated: false)
        XCTAssertEqual(label.alpha, 1)
        XCTAssertTrue(label.subviews.isEmpty)
    }

    func testNestedSkeletonsAreIndependent() {
        let outer = makeRoot()
        let inner = UIView(frame: CGRect(x: 0, y: 100, width: 300, height: 100))
        outer.addSubview(inner)
        let label = makeLabel("A", frame: labelFrame, in: inner)

        outer.showSkeleton()
        inner.showSkeleton()
        outer.hideSkeleton(animated: false)
        XCTAssertEqual(label.alpha, 0)
        inner.hideSkeleton(animated: false)
        XCTAssertEqual(label.alpha, 1)

        inner.showSkeleton()
        outer.showSkeleton()
        inner.hideSkeleton(animated: false)
        XCTAssertEqual(label.alpha, 0)
        outer.hideSkeleton(animated: false)
        XCTAssertEqual(label.alpha, 1)
    }

    // MARK: Geometry and environment

    func testMaskFollowsBounds() {
        let root = makeRoot()
        let label = makeLabel("A", frame: labelFrame, in: root)
        label.autoresizingMask = .flexibleWidth
        root.showSkeleton()
        XCTAssertEqual(maskBounds(of: root).width, 200, accuracy: 0.5)
        root.frame.size.width = 200
        container.layoutIfNeeded()
        XCTAssertEqual(maskBounds(of: root).width, 100, accuracy: 0.5)
    }

    func testEmptyStackedLabelsDoNotOverlap() {
        let root = makeRoot()
        let labels = [UILabel(), UILabel()]
        let stack = UIStackView(arrangedSubviews: labels)
        stack.axis = .vertical
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)
        stack.topAnchor.constraint(equalTo: root.topAnchor).isActive = true
        stack.leadingAnchor.constraint(equalTo: root.leadingAnchor).isActive = true
        root.showSkeleton()
        XCTAssertGreaterThanOrEqual(labels[1].frame.minY, labels[0].font.lineHeight.rounded(.down))
        XCTAssertGreaterThanOrEqual(labels[0].frame.width, 100)
    }

    /// `Int.max` is a valid way to say "no limit".
    func testUnlimitedLinesInEmptyLabelReserveOneLine() {
        let root = makeRoot()
        let label = makeLabel(nil, frame: .zero, in: root)
        label.numberOfLines = .max
        root.showSkeleton()
        XCTAssertEqual(label.text?.contains("\n"), false)
        root.hideSkeleton(animated: false)
        XCTAssertNil(label.text)
    }

    func testHugeRequestedLineCountIsLimited() {
        let root = makeRoot()
        let label = makeLabel(nil, frame: .zero, in: root)
        label.skeleton.lines = .max
        root.showSkeleton()
        XCTAssertFalse(maskBounds(of: root).isNull)
    }

    func testMaskFollowsDynamicType() {
        guard #available(iOS 17.0, *) else { return }
        let root = makeRoot()
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .body)
        label.adjustsFontForContentSizeCategory = true
        label.text = "A"
        label.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(label)
        label.topAnchor.constraint(equalTo: root.topAnchor).isActive = true
        label.leadingAnchor.constraint(equalTo: root.leadingAnchor).isActive = true
        window.traitOverrides.preferredContentSizeCategory = .large
        window.layoutIfNeeded()
        root.showSkeleton()
        let before = maskBounds(of: root).height
        window.traitOverrides.preferredContentSizeCategory = .accessibilityExtraLarge
        window.updateTraitsIfNeeded()
        window.layoutIfNeeded()
        XCTAssertGreaterThan(maskBounds(of: root).height, before * 1.5)
    }

    private func setStyle(_ style: UIUserInterfaceStyle) {
        window.overrideUserInterfaceStyle = style
        if #available(iOS 17.0, *) { window.updateTraitsIfNeeded() }
        window.layoutIfNeeded()
    }

    func testColorsFollowInterfaceStyle() throws {
        Skeleton.appearance.baseColor = UIColor { $0.userInterfaceStyle == .dark ? .white : .black }
        setStyle(.light)
        let root = makeRoot()
        root.showSkeleton()
        func baseWhite() throws -> CGFloat {
            let colors = try XCTUnwrap(root.skeletonSession?.overlay.gradientLayer.colors as? [CGColor])
            var white: CGFloat = -1
            UIColor(cgColor: colors[0]).getWhite(&white, alpha: nil)
            return white
        }
        XCTAssertEqual(try baseWhite(), 0)
        setStyle(.dark)
        XCTAssertEqual(try baseWhite(), 1)
    }

    // MARK: Threads

    /// Changing a view off the main thread is a mistake of the app, but it must not crash here.
    func testChangesFromBackgroundThreadDoNotCrash() {
        let scrollView = UIScrollView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        container.addSubview(scrollView)
        scrollView.showSkeleton()
        let observed = UncheckedView(view: scrollView)
        let done = expectation(description: "Observers called off the main thread")
        DispatchQueue.global().async {
            for key in ["hidden", "contentOffset", "contentSize"] {
                observed.view.willChangeValue(forKey: key)
                observed.view.didChangeValue(forKey: key)
            }
            done.fulfill()
        }
        wait(for: [done], timeout: 5)
        XCTAssertTrue(scrollView.isSkeletonActive)
    }

    // MARK: Animation

    func testAnimationReturnsAfterForeground() throws {
        let root = makeRoot()
        root.showSkeleton()
        let layer = try XCTUnwrap(root.skeletonSession?.overlay.gradientLayer)
        layer.removeAllAnimations()
        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        XCTAssertEqual(layer.animationKeys()?.count, 1)
    }

    func testReduceMotionStopsAnimationAndKeepsBlocks() throws {
        let root = makeRoot()
        _ = makeLabel("A", frame: labelFrame, in: root)
        root.showSkeleton()
        let layer = try XCTUnwrap(root.skeletonSession?.overlay.gradientLayer)
        XCTAssertEqual(layer.animationKeys()?.count, 1)
        SkeletonSession.isReduceMotionEnabled = { true }
        NotificationCenter.default.post(
            name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil
        )
        XCTAssertNil(layer.animationKeys())
        XCTAssertFalse(maskBounds(of: root).isNull)
    }

    // MARK: Touches

    func testTouchesStopAtOverlay() {
        let root = makeRoot()
        let button = UIButton(frame: labelFrame)
        root.addSubview(button)
        let rootTap = UITapGestureRecognizer()
        root.addGestureRecognizer(rootTap)
        let outerTap = UITapGestureRecognizer()
        container.addGestureRecognizer(outerTap)

        root.showSkeleton()
        let hit = root.hitTest(CGPoint(x: 20, y: 20), with: nil)
        XCTAssertTrue(hit is SkeletonOverlayView)
        XCTAssertEqual(hit?.gestureRecognizerShouldBegin(rootTap), false)
        XCTAssertEqual(hit?.gestureRecognizerShouldBegin(outerTap), true)

        root.hideSkeleton(animated: true)
        XCTAssertTrue(root.hitTest(CGPoint(x: 20, y: 20), with: nil) === button)
    }

    // MARK: Memory

    func testNothingLeaksWhenRootDiesWithActiveSkeleton() {
        weak var weakRoot: UIView?
        weak var weakSession: SkeletonSession?
        weak var weakOverlay: UIView?
        autoreleasepool {
            let root = makeRoot()
            _ = makeLabel("A", frame: labelFrame, in: root)
            root.showSkeleton()
            weakRoot = root
            weakSession = root.skeletonSession
            weakOverlay = root.skeletonSession?.overlay
            root.removeFromSuperview()
        }
        XCTAssertNil(weakRoot)
        XCTAssertNil(weakSession)
        XCTAssertNil(weakOverlay)
    }

    func testOverlayBesideLeafRootDiesWithRoot() {
        let parent = makeRoot()
        weak var weakLabel: UILabel?
        autoreleasepool {
            let label = makeLabel("A", frame: labelFrame, in: parent)
            label.showSkeleton()
            weakLabel = label
            label.removeFromSuperview()
        }
        XCTAssertNil(weakLabel)
        XCTAssertTrue(overlays(in: parent).isEmpty)
    }
}

/// Lets a test touch a view off the main thread on purpose.
private struct UncheckedView: @unchecked Sendable {
    nonisolated(unsafe) let view: NSObject
}
