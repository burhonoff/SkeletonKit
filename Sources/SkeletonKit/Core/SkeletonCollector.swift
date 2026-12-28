import UIKit

/// Finds the views that become skeleton blocks.
@MainActor
struct SkeletonCollector {
    struct Match {
        let view: UIView
        let leaf: SkeletonLeaf
    }

    /// Alpha the view has without the skeleton. The session itself sets leaves to alpha 0,
    /// and they must still be found on the next pass.
    var effectiveAlpha: (UIView) -> CGFloat = { $0.alpha }

    /// The root's own `isHidden` and `alpha` are not checked: it may be revealed later.
    func collect(in root: UIView) -> [Match] {
        guard !Self.isIgnored(root) else { return [] }
        return visit(root, root: root, clip: Clip())
    }

    static func isLeaf(_ view: UIView) -> Bool {
        switch view {
        case _ where isContent(view):
            return true
        case is UIScrollView:
            // A list that has no cells yet is still a container.
            return false
        case _ where hasExplicitShape(view):
            return true
        default:
            let hasSubviews = view.subviews.contains { !($0 is SkeletonOverlayView) }
            return !hasSubviews && hasVisibleBackground(view)
        }
    }

    /// Labels that give a leaf its size: the leaf itself, or the labels inside a container shown as
    /// one block. If they are empty, a self-sizing container would collapse.
    static func sizingLabels(of leaf: UIView) -> [UILabel] {
        if let label = leaf as? UILabel { return [label] }
        if isContent(leaf) || leaf is UIScrollView { return [] }
        return children(of: leaf)
            .filter { !($0 is SkeletonOverlayView) && !$0.isHidden && !$0.isSkeletonActive }
            .flatMap(sizingLabels)
    }

    static func isIgnored(_ view: UIView) -> Bool {
        view.storedSkeletonOptions?.isIgnored ?? false
    }

    // MARK: - Private

    /// Views that show content themselves; their subviews are an implementation detail.
    private static func isContent(_ view: UIView) -> Bool {
        view is UILabel || view is UIImageView || view is UIButton || view is UITextField || view is UITextView
    }

    /// A shape set by the app makes one block of the whole view, whatever is inside it.
    private static func hasExplicitShape(_ view: UIView) -> Bool {
        (view.storedSkeletonOptions?.shape ?? .automatic) != .automatic
    }

    /// What the clipping ancestors leave visible.
    @MainActor
    private struct Clip {
        var rect: CGRect?
        var rounded: [RoundedClip] = []

        func adding(_ view: UIView, in root: UIView) -> Clip {
            let frame = view.convert(view.bounds, to: root)
            var result = self
            let visible = rect.map(frame.intersection) ?? frame
            result.rect = visible.isNull ? .zero : visible
            if view.layer.cornerRadius > 0 {
                result.rounded.append(RoundedClip(
                    rect: frame, cornerRadius: view.layer.cornerRadius, corners: view.layer.maskedCorners
                ))
            }
            return result
        }
    }

    private func visit(_ view: UIView, root: UIView, clip: Clip) -> [Match] {
        if Self.isLeaf(view) {
            return [Match(view: view, leaf: makeLeaf(view, root: root, clip: clip))]
        }
        let childClip = view !== root && view.clipsToBounds ? clip.adding(view, in: root) : clip
        return Self.children(of: view)
            .filter(shouldVisit)
            .flatMap { visit($0, root: root, clip: childClip) }
    }

    /// A view with its own active skeleton takes care of itself.
    private func shouldVisit(_ view: UIView) -> Bool {
        !(view is SkeletonOverlayView)
            && !view.isHidden
            && effectiveAlpha(view) > 0
            && !Self.isIgnored(view)
            && !view.isSkeletonActive
    }

    /// Skips service views of UIKit containers (separators, cell backgrounds, scroll indicators),
    /// which would otherwise look like content.
    private static func children(of view: UIView) -> [UIView] {
        switch view {
        case let cell as UITableViewCell:
            return [cell.contentView] + [cell.accessoryView].compactMap { $0 }
        case let cell as UICollectionViewCell:
            return [cell.contentView]
        case let header as UITableViewHeaderFooterView:
            return [header.contentView]
        case let effect as UIVisualEffectView:
            return [effect.contentView]
        case let table as UITableView:
            return table.subviews.flatMap { subview -> [UIView] in
                if isTableContent(subview, of: table) { return [subview] }
                // UIKit puts the rows of an inset grouped table into a wrapper view.
                return subview.subviews.filter { isTableContent($0, of: table) }
            }
        case let collection as UICollectionView:
            return collectionContent(of: collection)
        case let scrollView as UIScrollView:
            return scrollView.subviews.filter { $0 !== scrollView.refreshControl && !isScrollIndicator($0) }
        default:
            return view.subviews
        }
    }

    /// UIKit has no public way to get the indicators, so they are told by the name of their class.
    private static func isScrollIndicator(_ view: UIView) -> Bool {
        let name = String(describing: type(of: view))
        return name.hasPrefix("_UI") && name.hasSuffix("ScrollIndicator")
    }

    /// Decoration views (section backgrounds, list separators) are skipped. They are reusable views
    /// just like headers, and only the layout attributes tell the two apart.
    private static func collectionContent(of collection: UICollectionView) -> [UIView] {
        let content = collection.subviews.flatMap { subview -> [UIView] in
            if subview is UICollectionViewCell { return [subview] }
            if subview === collection.backgroundView { return hasContent(subview) ? [subview] : [] }
            // UIKit puts the cells of a horizontally scrolling section into a nested scroll view.
            return subview is UIScrollView ? subview.subviews.filter { $0 is UICollectionViewCell } : []
        }
        let attributes = collection.collectionViewLayout.layoutAttributesForElements(in: collection.bounds) ?? []
        return content + attributes.compactMap { element in
            guard element.representedElementCategory == .supplementaryView,
                  let kind = element.representedElementKind else { return nil }
            return collection.supplementaryView(forElementKind: kind, at: element.indexPath)
        }
    }

    private static func isTableContent(_ view: UIView, of table: UITableView) -> Bool {
        view is UITableViewCell || view is UITableViewHeaderFooterView
            || view === table.tableHeaderView || view === table.tableFooterView
            || (view === table.backgroundView && hasContent(view))
    }

    /// `false` for a plain colored view, which is a background and not a block.
    private static func hasContent(_ view: UIView) -> Bool {
        type(of: view) != UIView.self || !view.subviews.isEmpty
    }

    private static func hasVisibleBackground(_ view: UIView) -> Bool {
        guard let color = view.backgroundColor else { return false }
        return color.resolvedColor(with: view.traitCollection).cgColor.alpha > 0
    }

    private func makeLeaf(_ view: UIView, root: UIView, clip: Clip) -> SkeletonLeaf {
        let options = view.storedSkeletonOptions
        return SkeletonLeaf(
            frame: view.convert(contentRect(of: view), to: root),
            content: content(of: view, options: options),
            shape: options?.shape ?? .automatic,
            ownCornerRadius: view.layer.cornerRadius,
            clip: clip.rect,
            roundedClips: clip.rounded
        )
    }

    private func contentRect(of view: UIView) -> CGRect {
        guard let textView = view as? UITextView else { return view.bounds }
        let inset = textView.textContainerInset
        let padding = textView.textContainer.lineFragmentPadding
        let rect = textView.bounds.inset(by: UIEdgeInsets(
            top: inset.top, left: inset.left + padding, bottom: inset.bottom, right: inset.right + padding
        ))
        return rect.isNull ? textView.bounds : rect
    }

    private func content(of view: UIView, options: SkeletonOptions?) -> SkeletonLeaf.Content {
        switch view {
        case let label as UILabel:
            return .text(TextMetrics(
                lineHeight: label.font.lineHeight,
                requestedLines: max(0, options?.lines ?? 0),
                maximumLines: label.numberOfLines,
                lastLineWidth: options?.lastLineWidth,
                horizontal: horizontalAlignment(label.textAlignment, in: label),
                vertical: .center
            ))
        case let textView as UITextView:
            let font = textView.font ?? .preferredFont(forTextStyle: .body)
            return .text(TextMetrics(
                lineHeight: font.lineHeight,
                requestedLines: max(0, options?.lines ?? 0),
                maximumLines: textView.textContainer.maximumNumberOfLines,
                lastLineWidth: options?.lastLineWidth,
                horizontal: horizontalAlignment(textView.textAlignment, in: textView),
                vertical: .top
            ))
        default:
            return .block
        }
    }

    private func horizontalAlignment(
        _ alignment: NSTextAlignment,
        in view: UIView
    ) -> TextMetrics.HorizontalAlignment {
        switch alignment {
        case .left: return .left
        case .center: return .center
        case .right: return .right
        default: return view.effectiveUserInterfaceLayoutDirection == .rightToLeft ? .right : .left
        }
    }
}
