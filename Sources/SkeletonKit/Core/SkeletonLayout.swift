import QuartzCore

/// Everything the layout needs to know about one leaf. Holds no reference to the view.
struct SkeletonLeaf: Equatable {
    enum Content: Equatable {
        case block
        case text(TextMetrics)
    }

    /// Frame in root coordinates.
    var frame: CGRect
    var content: Content
    var shape: SkeletonShape = .automatic
    /// Corner radius the view itself has.
    var ownCornerRadius: CGFloat = 0
    /// Visible area left by clipping ancestors, in root coordinates.
    var clip: CGRect?
    /// Clipping ancestors with rounded corners, in root coordinates.
    var roundedClips: [RoundedClip] = []
}

/// A clipping container with rounded corners.
struct RoundedClip: Equatable {
    var rect: CGRect
    var cornerRadius: CGFloat
    var corners: CACornerMask

    /// Whether a rounded corner cuts something off `other`, which already lies inside `rect`.
    func cuts(_ other: CGRect) -> Bool {
        let radius = min(cornerRadius, min(rect.width, rect.height) / 2)
        let left = other.minX - rect.minX, right = rect.maxX - other.maxX
        let top = other.minY - rect.minY, bottom = rect.maxY - other.maxY
        let distances: [(CACornerMask, CGFloat, CGFloat)] = [
            (.layerMinXMinYCorner, left, top), (.layerMaxXMinYCorner, right, top),
            (.layerMinXMaxYCorner, left, bottom), (.layerMaxXMaxYCorner, right, bottom)
        ]
        return distances.contains { corner, horizontal, vertical in
            guard corners.contains(corner), horizontal < radius, vertical < radius else { return false }
            return hypot(radius - horizontal, radius - vertical) > radius
        }
    }
}

struct TextMetrics: Equatable {
    enum HorizontalAlignment { case left, center, right }
    enum VerticalAlignment { case top, center }

    var lineHeight: CGFloat
    /// `0` derives the count from the height.
    var requestedLines = 0
    /// `0` means no limit.
    var maximumLines = 0
    var lastLineWidth: CGFloat?
    var horizontal: HorizontalAlignment = .left
    var vertical: VerticalAlignment = .center
}

/// One rounded rectangle of the mask.
struct SkeletonFigure: Equatable {
    var rect: CGRect
    var cornerRadius: CGFloat
    /// Rounded containers that cut the corners of this figure.
    var clips: [RoundedClip] = []
}

/// Turns leaves into figures. Pure: the result depends only on the arguments.
struct SkeletonLayout {
    static let defaultTextWidth: CGFloat = 120
    static let defaultLastLineWidth: CGFloat = 0.7
    /// Upper bound for line counts set by the app: `Int.max` is a valid `numberOfLines`.
    static let maximumLineCount = 100
    private static let minimumLineHeight: CGFloat = 2

    var containerWidth: CGFloat
    var cornerRadius: CGFloat
    var lineSpacing: CGFloat

    func figures(for leaves: [SkeletonLeaf]) -> [SkeletonFigure] {
        leaves.flatMap(figures(for:))
    }

    func figures(for leaf: SkeletonLeaf) -> [SkeletonFigure] {
        rects(for: leaf).compactMap { rect in
            let visible = leaf.clip.map(rect.intersection) ?? rect
            guard !visible.isNull, visible.width > 0, visible.height > 0 else { return nil }
            let limit = min(visible.width, visible.height) / 2
            return SkeletonFigure(
                rect: visible,
                cornerRadius: min(max(0, radius(for: leaf, rect: rect)), limit),
                clips: leaf.roundedClips.filter { $0.cuts(visible) }
            )
        }
    }

    static func lineCount(height: CGFloat, metrics: TextMetrics) -> Int {
        if metrics.requestedLines > 0 { return min(metrics.requestedLines, maximumLineCount) }
        guard metrics.lineHeight > 0, height.isFinite else { return 1 }
        let fitting = max(1, Int((height / metrics.lineHeight).rounded()))
        return metrics.maximumLines > 0 ? min(fitting, metrics.maximumLines) : fitting
    }

    // MARK: - Private

    private func rects(for leaf: SkeletonLeaf) -> [CGRect] {
        switch leaf.content {
        case .block:
            return [leaf.shape == .circle ? centeredSquare(in: leaf.frame) : leaf.frame]
        case .text(let metrics):
            let frame = textFrame(leaf.frame, metrics: metrics)
            return leaf.shape == .circle ? [centeredSquare(in: frame)] : lineRects(in: frame, metrics: metrics)
        }
    }

    private func radius(for leaf: SkeletonLeaf, rect: CGRect) -> CGFloat {
        switch leaf.shape {
        case .automatic:
            if case .block = leaf.content, leaf.ownCornerRadius > 0 { return leaf.ownCornerRadius }
            return cornerRadius
        case .rect: return 0
        case .rounded(let radius): return radius
        case .circle: return rect.width / 2
        }
    }

    /// Gives an empty label a usable size; a non-empty dimension is kept.
    private func textFrame(_ frame: CGRect, metrics: TextMetrics) -> CGRect {
        let fallbackLines = CGFloat(min(max(1, metrics.requestedLines), Self.maximumLineCount))
        let availableWidth = containerWidth - frame.minX
        let fallbackWidth = availableWidth > 0 ? min(Self.defaultTextWidth, availableWidth) : Self.defaultTextWidth
        let fallbackHeight = fallbackLines * metrics.lineHeight + (fallbackLines - 1) * lineSpacing
        return CGRect(
            x: frame.minX,
            y: frame.minY,
            width: frame.width > 0 ? frame.width : fallbackWidth,
            height: frame.height > 0 ? frame.height : fallbackHeight
        )
    }

    private func lineRects(in frame: CGRect, metrics: TextMetrics) -> [CGRect] {
        let count = Self.lineCount(height: frame.height, metrics: metrics)
        let gaps = CGFloat(count - 1)
        // Too many requested lines shrink the gaps first, so lines never leave the frame.
        let roomForGaps = max(0, frame.height - CGFloat(count) * Self.minimumLineHeight)
        let spacing = gaps > 0 ? min(max(0, lineSpacing), roomForGaps / gaps) : 0
        let height = min(metrics.lineHeight, (frame.height - gaps * spacing) / CGFloat(count))
        let totalHeight = CGFloat(count) * height + gaps * spacing
        let top = metrics.vertical == .top ? frame.minY : frame.midY - totalHeight / 2

        return (0..<count).map { index in
            let isLast = index == count - 1
            let width = frame.width * (isLast ? lastLineFraction(metrics, lineCount: count) : 1)
            return CGRect(
                x: originX(width: width, in: frame, alignment: metrics.horizontal),
                y: top + CGFloat(index) * (height + spacing),
                width: width,
                height: height
            )
        }
    }

    private func lastLineFraction(_ metrics: TextMetrics, lineCount: Int) -> CGFloat {
        let fraction = metrics.lastLineWidth ?? (lineCount > 1 ? Self.defaultLastLineWidth : 1)
        return min(max(fraction, 0), 1)
    }

    private func originX(width: CGFloat, in frame: CGRect, alignment: TextMetrics.HorizontalAlignment) -> CGFloat {
        switch alignment {
        case .left: return frame.minX
        case .center: return frame.midX - width / 2
        case .right: return frame.maxX - width
        }
    }

    private func centeredSquare(in frame: CGRect) -> CGRect {
        let side = min(frame.width, frame.height)
        return CGRect(x: frame.midX - side / 2, y: frame.midY - side / 2, width: side, height: side)
    }
}
