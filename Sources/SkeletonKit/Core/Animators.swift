import UIKit

private enum AnimationConstants {
    static let key = "SkeletonKit.animation"
    static let minimumDuration: TimeInterval = 0.1
    static let pulseMinimumOpacity: Float = 0.45
}

/// Moves the highlight across the layer in reading direction.
@MainActor
final class ShimmerAnimator: SkeletonAnimator {
    static let before: [NSNumber] = [-1, -0.5, 0]
    static let after: [NSNumber] = [1, 1.5, 2]

    private let duration: TimeInterval

    init(duration: TimeInterval) {
        self.duration = max(duration, AnimationConstants.minimumDuration)
    }

    func start(on layer: CAGradientLayer, isRightToLeft: Bool) {
        let animation = CABasicAnimation(keyPath: #keyPath(CAGradientLayer.locations))
        animation.fromValue = isRightToLeft ? Self.after : Self.before
        animation.toValue = isRightToLeft ? Self.before : Self.after
        animation.duration = duration
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        layer.add(animation, forKey: AnimationConstants.key)
    }

    func stop(on layer: CAGradientLayer) {
        layer.removeAnimation(forKey: AnimationConstants.key)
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
        case .shimmer(let duration): return ShimmerAnimator(duration: duration)
        case .pulse(let duration): return PulseAnimator(duration: duration)
        case .none: return nil
        case .custom(let animator): return animator
        }
    }
}
