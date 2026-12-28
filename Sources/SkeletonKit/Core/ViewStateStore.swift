import UIKit

/// Remembers every property the skeleton changes and puts it back.
///
/// A value is restored only if it is still the one the library set; otherwise the app has
/// changed it meanwhile, and the app's value wins. Views are held weakly.
@MainActor
final class ViewStateStore {
    private struct Placeholder {
        weak var label: UILabel?
        let original: String?
        /// Read back from the label: a subclass may change the text in its setter.
        let substitute: String?
    }

    private struct LeafRecord {
        weak var view: UIView?
        let alpha: CGFloat
    }

    private struct AccessibilityRecord {
        weak var view: UIView?
        weak var replacement: UIView?
        let isElement: Bool
        let elements: [Any]?
    }

    private struct HiddenElementRecord {
        weak var view: UIView?
        let isHidden: Bool
    }

    private var leaves: [ObjectIdentifier: LeafRecord] = [:]
    private var placeholders: [ObjectIdentifier: Placeholder] = [:]
    private var accessibility: AccessibilityRecord?
    private var hiddenElements: [ObjectIdentifier: HiddenElementRecord] = [:]

    func effectiveAlpha(of view: UIView) -> CGFloat {
        guard view.alpha == 0, let record = record(for: view) else { return view.alpha }
        return record.alpha
    }

    /// Hides `views` and fills empty `labels`; anything changed earlier but not listed is restored.
    func hideOnly(_ views: [UIView], filling labels: [UILabel]) {
        let keptViews = Set(views.map { ObjectIdentifier($0) })
        let keptLabels = Set(labels.map { ObjectIdentifier($0) })
        leaves.filter { !keptViews.contains($0.key) }.values.forEach(restore)
        leaves = leaves.filter { keptViews.contains($0.key) }
        placeholders.filter { !keptLabels.contains($0.key) }.values.forEach(restore)
        placeholders = placeholders.filter { keptLabels.contains($0.key) }
        hide(views, filling: labels)
    }

    func hide(_ views: [UIView], filling labels: [UILabel]) {
        for view in views {
            leaves[ObjectIdentifier(view)] = LeafRecord(view: view, alpha: effectiveAlpha(of: view))
            if view.alpha != 0 { view.alpha = 0 }
        }
        for label in labels {
            let id = ObjectIdentifier(label)
            placeholders[id] = fillIfEmpty(label, existing: placeholders[id])
        }
    }

    /// Restores `view` and everything inside it.
    func release(_ view: UIView) {
        let id = ObjectIdentifier(view)
        leaves.removeValue(forKey: id).map(restore)
        placeholders.removeValue(forKey: id).map(restore)
        view.subviews.forEach(release)
    }

    /// Makes `replacement` the only accessible element inside `container`.
    func replaceAccessibility(of container: UIView, with replacement: UIView) {
        guard accessibility == nil else { return }
        accessibility = AccessibilityRecord(
            view: container,
            replacement: replacement,
            isElement: container.isAccessibilityElement,
            elements: container.accessibilityElements
        )
        container.isAccessibilityElement = false
        container.accessibilityElements = [replacement]
    }

    /// Hides whole views from VoiceOver. Needed for lists: they build their accessibility tree
    /// from cells and ignore `accessibilityElements`.
    func hideFromAccessibility(_ views: [UIView]) {
        for view in views {
            let id = ObjectIdentifier(view)
            if hiddenElements[id]?.view !== view {
                hiddenElements[id] = HiddenElementRecord(view: view, isHidden: view.accessibilityElementsHidden)
            }
            view.accessibilityElementsHidden = true
        }
    }

    func restoreAccessibility() {
        restoreHiddenElements()
        guard let record = accessibility else { return }
        accessibility = nil
        guard let view = record.view else { return }
        if !view.isAccessibilityElement { view.isAccessibilityElement = record.isElement }
        if let current = view.accessibilityElements, current.count == 1,
           let element = current.first as? UIView, element === record.replacement {
            view.accessibilityElements = record.elements
        }
    }

    func restoreAll() {
        hideOnly([], filling: [])
        restoreAccessibility()
    }

    // MARK: - Private

    private func restoreHiddenElements() {
        for record in hiddenElements.values {
            guard let view = record.view, view.accessibilityElementsHidden else { continue }
            view.accessibilityElementsHidden = record.isHidden
        }
        hiddenElements = [:]
    }

    /// The identity check protects against a new view allocated at a freed address.
    private func record(for view: UIView) -> LeafRecord? {
        guard let record = leaves[ObjectIdentifier(view)], record.view === view else { return nil }
        return record
    }

    private func restore(_ record: LeafRecord) {
        guard let view = record.view else { return }
        if view.alpha == 0 { view.alpha = record.alpha }
    }

    private func restore(_ placeholder: Placeholder) {
        guard let label = placeholder.label, label.text == placeholder.substitute else { return }
        label.text = placeholder.original
    }

    /// An empty label has no intrinsic height: stacked labels would overlap and self-sizing rows
    /// would collapse. Invisible text makes Auto Layout reserve the space.
    private func fillIfEmpty(_ label: UILabel, existing: Placeholder?) -> Placeholder? {
        if let existing, existing.label === label, label.text == existing.substitute { return existing }
        guard (label.text ?? "").isEmpty else { return nil }
        let original = label.text
        label.text = substituteText(for: label)
        return Placeholder(label: label, original: original, substitute: label.text)
    }

    private func substituteText(for label: UILabel) -> String {
        let space = "\u{00A0}"
        let spaceWidth = (space as NSString).size(withAttributes: [.font: label.font as Any]).width
        let count = spaceWidth > 0 ? Int((SkeletonLayout.defaultTextWidth / spaceWidth).rounded(.up)) : 1
        let line = String(repeating: space, count: max(1, count))
        return Array(repeating: line, count: substituteLineCount(for: label)).joined(separator: "\n")
    }

    /// A huge `numberOfLines` means "no limit", like `0`, and reserves one line.
    private func substituteLineCount(for label: UILabel) -> Int {
        let limit = SkeletonLayout.maximumLineCount
        let requested = label.storedSkeletonOptions?.lines ?? 0
        if requested > 0 { return min(requested, limit) }
        return label.numberOfLines > limit ? 1 : max(1, label.numberOfLines)
    }
}
