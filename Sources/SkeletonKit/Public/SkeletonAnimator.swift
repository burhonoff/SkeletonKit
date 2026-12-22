import UIKit

/// Animates the single gradient layer that draws all blocks of one skeleton.
///
/// One animator may serve several skeletons at once, so do not keep per-layer state in it.
@MainActor
public protocol SkeletonAnimator: AnyObject {
    /// Adds the animation. `stop(on:)` is always called first.
    ///
    /// The layer is horizontal, its colors are base, highlight, base. At rest its `locations`
    /// keep the highlight outside the visible area.
    /// - Parameters:
    ///   - layer: The layer to animate. Do not change its `frame` or `mask`.
    ///   - isRightToLeft: `true` when the skeleton's view uses a right-to-left layout.
    func start(on layer: CAGradientLayer, isRightToLeft: Bool)

    /// Removes everything `start(on:isRightToLeft:)` added. Must be safe without a prior start.
    func stop(on layer: CAGradientLayer)
}
