import UIKit

private enum AnimationConstants {
    static let key = "SkeletonKit.animation"
    static let minimumDuration: TimeInterval = 0.1
    static let pulseMinimumOpacity: Float = 0.45
}

/// Start and end of a gradient in unit coordinates.
struct GradientAxis: Equatable {
    static let horizontal = GradientAxis(start: CGPoint(x: 0, y: 0.5), end: CGPoint(x: 1, y: 0.5))

    let start: CGPoint
    let end: CGPoint
}

extension CAGradientLayer {
    func setAxis(_ axis: GradientAxis) {
        CATransaction.withoutImplicitAnimations {
            startPoint = axis.start
            endPoint = axis.end
        }
    }
}

extension Skeleton.ShimmerDirection {
    /// The highlight always moves from `start` to `end`.
    func axis(isRightToLeft: Bool) -> GradientAxis {
        switch self {
        case .leadingToTrailing:
            return (isRightToLeft ? Self.rightToLeft : .leftToRight).axis(isRightToLeft: isRightToLeft)
        case .leftToRight:
            return .horizontal
        case .rightToLeft:
            return GradientAxis(start: GradientAxis.horizontal.end, end: GradientAxis.horizontal.start)
        case .topToBottom:
            return GradientAxis(start: CGPoint(x: 0.5, y: 0), end: CGPoint(x: 0.5, y: 1))
        case .bottomToTop:
            return GradientAxis(start: CGPoint(x: 0.5, y: 1), end: CGPoint(x: 0.5, y: 0))
        case .topLeftToBottomRight:
            return GradientAxis(start: CGPoint(x: 0, y: 0), end: CGPoint(x: 1, y: 1))
        case .topRightToBottomLeft:
            return GradientAxis(start: CGPoint(x: 1, y: 0), end: CGPoint(x: 0, y: 1))
        case .bottomLeftToTopRight:
            return GradientAxis(start: CGPoint(x: 0, y: 1), end: CGPoint(x: 1, y: 0))
        case .bottomRightToTopLeft:
            return GradientAxis(start: CGPoint(x: 1, y: 1), end: CGPoint(x: 0, y: 0))
        }
    }
}

/// Runs one animator at a time on a layer. Isolated to the main actor as a whole, so the session's
/// `deinit` can hand it over there.
@MainActor
final class AnimationRunner {
    private let layer: CAGradientLayer
    private var animator: SkeletonAnimator?

    init(layer: CAGradientLayer) {
        self.layer = layer
    }

    func start(_ animation: Skeleton.Animation, isRightToLeft: Bool) {
        stop()
        animator = animation.makeAnimator()
        animator?.start(on: layer, isRightToLeft: isRightToLeft)
    }

    func stop() {
        animator?.stop(on: layer)
        animator = nil
    }
}

/// Moves the highlight across the layer in the given direction.
@MainActor
final class ShimmerAnimator: SkeletonAnimator {
    static let before: [NSNumber] = [-1, -0.5, 0]
    static let after: [NSNumber] = [1, 1.5, 2]

    private let duration: TimeInterval
    private let direction: Skeleton.ShimmerDirection

    init(duration: TimeInterval, direction: Skeleton.ShimmerDirection) {
        self.duration = max(duration, AnimationConstants.minimumDuration)
        self.direction = direction
    }

    func start(on layer: CAGradientLayer, isRightToLeft: Bool) {
        layer.setAxis(direction.axis(isRightToLeft: isRightToLeft))
        let animation = CABasicAnimation(keyPath: #keyPath(CAGradientLayer.locations))
        animation.fromValue = Self.before
        animation.toValue = Self.after
        animation.duration = duration
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        layer.add(animation, forKey: AnimationConstants.key)
    }

    func stop(on layer: CAGradientLayer) {
        layer.removeAnimation(forKey: AnimationConstants.key)
        // `SkeletonAnimator` promises a horizontal layer to the next animator.
        layer.setAxis(.horizontal)
    }
}

/// Fades the blocks out and back in.
@MainActor
final class PulseAnimator: SkeletonAnimator {
    private let duration: TimeInterval

    init(duration: TimeInterval) {
        self.duration = max(duration, AnimationConstants.minimumDuration)
    }

    func start(on layer: CAGradientLayer, isRightToLeft: Bool) {
        let animation = CABasicAnimation(keyPath: #keyPath(CALayer.opacity))
        animation.fromValue = 1
        animation.toValue = AnimationConstants.pulseMinimumOpacity
        animation.duration = duration / 2
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        animation.isRemovedOnCompletion = false
        layer.add(animation, forKey: AnimationConstants.key)
    }

    func stop(on layer: CAGradientLayer) {
        layer.removeAnimation(forKey: AnimationConstants.key)
    }
}

extension Skeleton.Animation {
    @MainActor
    func makeAnimator() -> SkeletonAnimator? {
        switch self {
        case .shimmer(let duration, let direction):
            return ShimmerAnimator(duration: duration, direction: direction)
        case .pulse(let duration): return PulseAnimator(duration: duration)
        case .none: return nil
        case .custom(let animator): return animator
        }
    }
}
