import UIKit
import XCTest
@testable import SkeletonKit

@MainActor
final class ShimmerDirectionTests: SkeletonTestCase {
    private let horizontal = [CGPoint(x: 0, y: 0.5), CGPoint(x: 1, y: 0.5)]

    func testEveryDirectionSetsGradientPoints() throws {
        let expected: [(Skeleton.ShimmerDirection, CGPoint, CGPoint)] = [
            (.leadingToTrailing, CGPoint(x: 0, y: 0.5), CGPoint(x: 1, y: 0.5)),
            (.leftToRight, CGPoint(x: 0, y: 0.5), CGPoint(x: 1, y: 0.5)),
            (.rightToLeft, CGPoint(x: 1, y: 0.5), CGPoint(x: 0, y: 0.5)),
            (.topToBottom, CGPoint(x: 0.5, y: 0), CGPoint(x: 0.5, y: 1)),
            (.bottomToTop, CGPoint(x: 0.5, y: 1), CGPoint(x: 0.5, y: 0)),
            (.topLeftToBottomRight, CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 1)),
            (.topRightToBottomLeft, CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1)),
            (.bottomLeftToTopRight, CGPoint(x: 0, y: 1), CGPoint(x: 1, y: 0)),
            (.bottomRightToTopLeft, CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 0))
        ]
        for (direction, start, end) in expected {
            let layer = try showShimmer(direction)
            XCTAssertEqual(points(of: layer), [start, end], "\(direction)")
            XCTAssertEqual(try animatedLocations(of: layer), [ShimmerAnimator.before, ShimmerAnimator.after])
        }
    }

    func testDefaultDirectionFollowsLayoutDirection() throws {
        Skeleton.appearance.animation = .shimmer(duration: 1)
        XCTAssertEqual(points(of: try show(.forceLeftToRight)), horizontal)
        XCTAssertEqual(points(of: try show(.forceRightToLeft)), horizontal.reversed())
    }

    func testExplicitDirectionIgnoresLayoutDirection() throws {
        Skeleton.appearance.animation = .shimmer(duration: 1, direction: .leftToRight)
        XCTAssertEqual(points(of: try show(.forceRightToLeft)), horizontal)
    }

    func testRepeatedShowAppliesNewDirectionWithOneAnimation() throws {
        let root = makeRoot()
        Skeleton.appearance.animation = .shimmer(duration: 1, direction: .topToBottom)
        root.showSkeleton()
        let layer = try XCTUnwrap(root.skeletonSession?.overlay.gradientLayer)
        // Commits the layer: only then would a property change add an implicit animation.
        CATransaction.flush()
        Skeleton.appearance.animation = .shimmer(duration: 1, direction: .bottomToTop)
        root.showSkeleton()
        XCTAssertEqual(points(of: layer), [CGPoint(x: 0.5, y: 1), CGPoint(x: 0.5, y: 0)])
        XCTAssertEqual(layer.animationKeys()?.count, 1)
    }

    /// `SkeletonAnimator` promises a horizontal layer to the next animator.
    func testReplacingShimmerRestoresHorizontalLayer() throws {
        let root = makeRoot()
        Skeleton.appearance.animation = .shimmer(duration: 1, direction: .topToBottom)
        root.showSkeleton()
        Skeleton.appearance.animation = .pulse(duration: 1)
        root.showSkeleton()
        let layer = try XCTUnwrap(root.skeletonSession?.overlay.gradientLayer)
        XCTAssertEqual(points(of: layer), horizontal)
    }

    // MARK: - Helpers

    private func showShimmer(_ direction: Skeleton.ShimmerDirection) throws -> CAGradientLayer {
        Skeleton.appearance.animation = .shimmer(duration: 1, direction: direction)
        return try show(.forceLeftToRight)
    }

    private func show(_ attribute: UISemanticContentAttribute) throws -> CAGradientLayer {
        let root = makeRoot()
        root.semanticContentAttribute = attribute
        root.showSkeleton()
        return try XCTUnwrap(root.skeletonSession?.overlay.gradientLayer)
    }

    private func points(of layer: CAGradientLayer) -> [CGPoint] {
        [layer.startPoint, layer.endPoint]
    }

    private func animatedLocations(of layer: CAGradientLayer) throws -> [[NSNumber]] {
        let key = try XCTUnwrap(layer.animationKeys()?.first)
        let animation = try XCTUnwrap(layer.animation(forKey: key) as? CABasicAnimation)
        return [
            try XCTUnwrap(animation.fromValue as? [NSNumber]),
            try XCTUnwrap(animation.toValue as? [NSNumber])
        ]
    }
}
