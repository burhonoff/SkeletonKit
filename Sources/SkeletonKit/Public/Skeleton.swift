import UIKit

/// Namespace for library-wide settings.
public enum Skeleton {

    /// Defaults for every skeleton. A skeleton reads them when `showSkeleton()` is called;
    /// call `showSkeleton()` again to apply later changes to an active one.
    @MainActor public static var appearance = Appearance()

    /// Visual settings of skeleton blocks.
    public struct Appearance {
        /// Main color of the blocks.
        public var baseColor: UIColor = .systemGray5
        /// Color of the moving shimmer highlight.
        public var highlightColor: UIColor = .systemGray6
        /// Corner radius for text lines and for views that have no corner radius of their own.
        public var cornerRadius: CGFloat = 6
        /// Vertical gap between text lines.
        public var lineSpacing: CGFloat = 8
        /// Animation of the blocks. Never runs while Reduce Motion is on.
        public var animation: Animation = .shimmer(duration: 1.4)
    }

    /// Animation of skeleton blocks.
    public enum Animation {
        /// A moving highlight. `duration` is one pass, in seconds.
        case shimmer(duration: TimeInterval, direction: ShimmerDirection = .leadingToTrailing)
        /// Fading out and back in. `duration` is one full cycle, in seconds.
        case pulse(duration: TimeInterval)
        /// Static blocks.
        case none
        /// Your own animation.
        case custom(SkeletonAnimator)
    }

    /// Direction in which the shimmer highlight moves.
    public enum ShimmerDirection: Sendable {
        /// Reading direction: left to right, or right to left in right-to-left layouts.
        case leadingToTrailing
        case leftToRight
        case rightToLeft
        case topToBottom
        case bottomToTop
        case topLeftToBottomRight
        case topRightToBottomLeft
        case bottomLeftToTopRight
        case bottomRightToTopLeft
    }
}
