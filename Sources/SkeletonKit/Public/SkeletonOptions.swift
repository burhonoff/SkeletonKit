import UIKit

/// Shape of a skeleton block.
public enum SkeletonShape: Equatable, Sendable {
    /// The view's own corner radius, or `Skeleton.appearance.cornerRadius` if it has none.
    case automatic
    /// Square corners.
    case rect
    /// The given corner radius.
    case rounded(CGFloat)
    /// A circle centered in the view; its diameter is the shorter side.
    case circle
}

/// Per-view skeleton settings. Set them before `showSkeleton()`.
@MainActor
public final class SkeletonOptions {
    /// Number of text lines for labels and text views. `0` derives it from height and font.
    public var lines = 0

    /// Width of the last text line as a fraction of the full width, `0...1`.
    ///
    /// `nil` picks a shorter last line for multi-line text and full width for a single line.
    public var lastLineWidth: CGFloat?

    /// Shape of the block.
    ///
    /// Any value except `.automatic` turns a container into one block of this shape; its subviews
    /// get no blocks of their own. Scroll views, tables and collections always stay containers.
    public var shape: SkeletonShape = .automatic

    /// Excludes the view and all its subviews: they stay visible and get no blocks.
    ///
    /// They also keep receiving touches, except inside list cells and section headers.
    public var isIgnored = false

    init() {}
}
