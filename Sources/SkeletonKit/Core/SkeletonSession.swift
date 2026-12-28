import UIKit

/// One active skeleton: connects collector, layout, renderer, animator and list adapter.
/// Owned by the root view; refers to it weakly.
@MainActor
final class SkeletonSession {
    /// Replaceable in tests: the system setting cannot be changed from code.
    static var isReduceMotionEnabled: () -> Bool = { UIAccessibility.isReduceMotionEnabled }

    static let fadeKey = "SkeletonKit.fade"

    let overlay: SkeletonOverlayView
    private weak var root: UIView?
    private let state = ViewStateStore()
    private var appearance = Skeleton.appearance
    private let animation: AnimationRunner
    private var listAdapter: ListAdapter?
    private var observations: [NSKeyValueObservation] = []
    private var isRefreshing = false
    private var isPresented = false
    private var needsScrollToTop = false

    init(root: UIView) {
        self.root = root
        overlay = SkeletonOverlayView(target: root)
        animation = AnimationRunner(layer: overlay.gradientLayer)
        overlay.session = self
        observations = observeVisibility(of: root) + observeScrolling(of: root)
    }

    /// The overlay of a leaf root lives in the superview and would outlive the root.
    /// `hideSkeleton()` releases the session too, so an overlay that is fading out is left alone.
    deinit {
        let overlay = overlay
        let animation = animation
        let state = state
        MainThread.run {
            animation.stop()
            // Views moved out of the root outlive it and must not stay invisible.
            state.restoreAll()
            Self.removeUnlessDismissing(overlay)
        }
    }

    private static func removeUnlessDismissing(_ overlay: SkeletonOverlayView) {
        if !overlay.isDismissing { overlay.removeFromSuperview() }
    }

    // MARK: - Lifecycle

    func installList(_ adapter: ListAdapter) {
        if !isPresented, let list = root as? UIScrollView {
            needsScrollToTop = list.window == nil && list.contentOffset == .zero
        }
        listAdapter?.uninstall()
        adapter.prepareCell = { [weak self] cell in self?.hideContent(of: cell) }
        listAdapter = adapter
        adapter.install()
    }

    func present(animated: Bool) {
        let isAppearing = !isPresented
        let previousAlpha = root?.alpha ?? 1
        appearance = Skeleton.appearance
        overlay.setColors(base: appearance.baseColor, highlight: appearance.highlightColor)
        takeOverFromOuterSession()
        refresh()
        startAnimation(restarting: false)
        guard isAppearing else { return }
        isPresented = true
        if animated { fadeIn(from: previousAlpha) }
        UIAccessibility.post(notification: .announcement, argument: SkeletonOverlayView.loadingText)
    }

    /// The root must already have dropped the session.
    func finish(animated: Bool) {
        overlay.session = nil
        observations = []
        cancelFade()
        let isInsideRoot = isOverlayInsideRoot
        UIView.performWithoutAnimation {
            state.restoreAll()
            listAdapter?.uninstall()
        }
        listAdapter = nil
        if animated { fadeOut() }
        // Inside the root the transition already shows the blocks fading.
        overlay.dismiss(animated: animated && !isInsideRoot) { [animation] in animation.stop() }
        handBackToOuterSession()
        UIAccessibility.post(notification: .layoutChanged, argument: nil)
    }

    // MARK: - Blocks

    /// Recalculates the blocks for the current geometry.
    func refresh() {
        guard let root, !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        mountOverlay(on: root)
        layoutHost()
        scrollToTopIfNeeded()
        hideContent(of: root, exclusively: true)
        // Placeholder text in empty labels may have moved the views.
        layoutHost()
        let matches = hideContent(of: root, exclusively: true)
        hideListContentFromAccessibility(root)

        let layout = SkeletonLayout(
            containerWidth: root.bounds.maxX,
            cornerRadius: appearance.cornerRadius,
            lineSpacing: appearance.lineSpacing
        )
        let figures = layout.figures(for: matches.map(\.leaf)).map { figure in
            var figure = figure
            figure.rect = overlayRect(figure.rect, of: root)
            for index in figure.clips.indices {
                figure.clips[index].rect = overlayRect(figure.clips[index].rect, of: root)
            }
            return figure
        }
        overlay.render(figures)
    }

    private func overlayRect(_ rect: CGRect, of root: UIView) -> CGRect {
        if isOverlayInsideRoot { return overlay.convert(rect, from: root) }
        // Beside the root the overlay has the same size and transform. Converting through the
        // superview would enlarge the rect if the transform rotates.
        return rect.offsetBy(dx: -root.bounds.minX, dy: -root.bounds.minY)
    }

    @discardableResult
    private func hideContent(of view: UIView, exclusively: Bool = false) -> [SkeletonCollector.Match] {
        let matches = SkeletonCollector(effectiveAlpha: state.effectiveAlpha).collect(in: view)
        // Hiding the view that contains the overlay would hide the overlay too.
        let views = matches.map(\.view).filter { $0 !== overlay.superview }
        let labels = matches.flatMap { SkeletonCollector.sizingLabels(of: $0.view) }
        UIView.performWithoutAnimation {
            if exclusively { state.hideOnly(views, filling: labels) } else { state.hide(views, filling: labels) }
        }
        return matches
    }

    private func hideListContentFromAccessibility(_ root: UIView) {
        guard Self.isList(root) else { return }
        state.hideFromAccessibility(root.subviews.filter { $0 !== overlay })
    }

    /// Outside a window forced layout makes table views log warnings; the overlay asks for
    /// another pass as soon as it enters a window.
    private func layoutHost() {
        guard overlay.window != nil else { return }
        overlay.superview?.layoutIfNeeded()
    }

    /// UIKit applies `contentInset` to the initial offset only if the content is shorter than the
    /// list. Placeholders may be longer, and the real content would then start scrolled down.
    private func scrollToTopIfNeeded() {
        guard needsScrollToTop, let list = root as? UIScrollView, list.window != nil, !list.bounds.isEmpty else {
            return
        }
        needsScrollToTop = false
        let top = -list.adjustedContentInset.top
        // A positive offset means that the app has scrolled the list itself.
        if list.contentOffset.y > top, list.contentOffset.y <= 0 { list.contentOffset.y = top }
    }

    // MARK: - Nested skeletons

    /// The closest skeleton around this one: only it can hold views inside this root.
    private var outerSession: SkeletonSession? {
        var ancestor = root?.superview
        while let view = ancestor {
            if let session = view.skeletonSession { return session }
            ancestor = view.superview
        }
        return nil
    }

    /// Only the views that change hands are touched at once. The outer skeleton recalculates its
    /// blocks in the next layout pass, once for any number of inner skeletons.
    private func takeOverFromOuterSession() {
        guard let root, let outer = outerSession else { return }
        UIView.performWithoutAnimation { outer.state.release(root) }
        outer.overlay.setNeedsLayout()
    }

    private func handBackToOuterSession() {
        guard let root, let outer = outerSession else { return }
        outer.hideContent(of: root)
        outer.overlay.setNeedsLayout()
    }

    /// An overlay beside a leaf root is not hidden together with it.
    private func observeVisibility(of root: UIView) -> [NSKeyValueObservation] {
        [root.observe(\.isHidden) { [weak self] _, _ in
            MainThread.run { [weak self] in self?.syncOverlayVisibility() }
        }]
    }

    private func syncOverlayVisibility() {
        guard let root else { return }
        overlay.isHidden = overlay.superview !== root && root.isHidden
    }

    private func observeScrolling(of root: UIView) -> [NSKeyValueObservation] {
        guard let scrollView = root as? UIScrollView else { return [] }
        let invalidate: @Sendable () -> Void = { [weak overlay] in
            MainThread.run { [weak overlay] in overlay?.setNeedsLayout() }
        }
        return [
            scrollView.observe(\.contentOffset) { _, _ in invalidate() },
            scrollView.observe(\.contentSize) { _, _ in invalidate() }
        ]
    }

    // MARK: - Overlay placement

    /// The overlay goes inside the root. A leaf root (a single label or image) is hidden with
    /// alpha, which would hide the overlay as well, so there the overlay goes next to it.
    private func mountOverlay(on root: UIView) {
        let isBesideRoot = SkeletonCollector.isLeaf(root) && root.superview != nil
        let host = isBesideRoot ? root.superview ?? root : Self.innerHost(of: root)

        if overlay.superview !== host {
            removeDismissedOverlays(of: root, from: host)
            state.restoreAccessibility()
            if isBesideRoot {
                host.insertSubview(overlay, aboveSubview: root)
            } else {
                host.addSubview(overlay)
                if !Self.isList(root) { state.replaceAccessibility(of: root, with: overlay) }
            }
            pinOverlay(to: root)
            syncOverlayVisibility()
        } else if !isBesideRoot, host.subviews.last !== overlay {
            host.bringSubviewToFront(overlay)
        }
        if isBesideRoot { followTransform(of: root) }
    }

    /// Constraints ignore transforms, so the overlay has to repeat the one of its neighbour.
    private func followTransform(of root: UIView) {
        guard !CATransform3DEqualToTransform(overlay.layer.transform, root.layer.transform) else { return }
        CATransaction.withoutImplicitAnimations { overlay.layer.transform = root.layer.transform }
    }

    private static func isList(_ view: UIView) -> Bool {
        view is UITableView || view is UICollectionView
    }

    private static func innerHost(of root: UIView) -> UIView {
        (root as? UIVisualEffectView)?.contentView ?? root
    }

    private func removeDismissedOverlays(of root: UIView, from host: UIView) {
        host.subviews
            .compactMap { $0 as? SkeletonOverlayView }
            .filter { $0 !== overlay && $0.session == nil && $0.target === root }
            .forEach { $0.removeFromSuperview() }
    }

    /// In a scroll view the overlay covers the visible area and does not affect the content size.
    private func pinOverlay(to root: UIView) {
        if let guide = (root as? UIScrollView)?.frameLayoutGuide, overlay.superview === root {
            NSLayoutConstraint.activate([
                overlay.leftAnchor.constraint(equalTo: guide.leftAnchor),
                overlay.rightAnchor.constraint(equalTo: guide.rightAnchor),
                overlay.topAnchor.constraint(equalTo: guide.topAnchor),
                overlay.bottomAnchor.constraint(equalTo: guide.bottomAnchor)
            ])
        } else {
            NSLayoutConstraint.activate([
                overlay.leftAnchor.constraint(equalTo: root.leftAnchor),
                overlay.rightAnchor.constraint(equalTo: root.rightAnchor),
                overlay.topAnchor.constraint(equalTo: root.topAnchor),
                overlay.bottomAnchor.constraint(equalTo: root.bottomAnchor)
            ])
        }
    }

    // MARK: - Fade

    /// Cross-fades from the content to the blocks. Beside a leaf root the overlay is a separate
    /// view, so the two fade towards each other.
    private func fadeIn(from alpha: CGFloat) {
        guard let root, canFade else { return }
        if isOverlayInsideRoot {
            addTransition(to: root.layer)
        } else {
            addOpacityAnimation(to: root.layer, from: alpha, to: 0)
            addOpacityAnimation(to: overlay.layer, from: 0, to: 1)
        }
    }

    /// Cross-fades from the blocks to the restored content as a whole: content that no block
    /// covered would otherwise pop in at once. Call it before the overlay is removed.
    private func fadeOut() {
        guard let root, canFade else { return }
        if isOverlayInsideRoot {
            addTransition(to: root.layer)
        } else {
            addOpacityAnimation(to: root.layer, from: 0, to: root.alpha)
        }
    }

    private var canFade: Bool { root?.window != nil && UIView.areAnimationsEnabled }

    private var isOverlayInsideRoot: Bool {
        guard let root, let host = overlay.superview else { return false }
        return host === root || host === Self.innerHost(of: root)
    }

    /// A layer runs one transition at a time, whatever its key. One started by the app already
    /// covers the change and is kept.
    private func addTransition(to layer: CALayer) {
        if let running = layer.animation(forKey: kCATransition), !Self.isOwn(running) { return }
        let transition = CATransition()
        transition.setValue(true, forKey: Self.fadeKey)
        transition.type = .fade
        transition.duration = SkeletonOverlayView.fadeDuration
        layer.add(transition, forKey: kCATransition)
    }

    private func addOpacityAnimation(to layer: CALayer, from: CGFloat, to: CGFloat) {
        let animation = CABasicAnimation(keyPath: #keyPath(CALayer.opacity))
        animation.fromValue = from
        animation.toValue = to
        animation.duration = SkeletonOverlayView.fadeDuration
        layer.add(animation, forKey: Self.fadeKey)
    }

    private static func isOwn(_ animation: CAAnimation) -> Bool {
        animation.value(forKey: fadeKey) as? Bool == true
    }

    private func cancelFade() {
        if let running = root?.layer.animation(forKey: kCATransition), Self.isOwn(running) {
            root?.layer.removeAnimation(forKey: kCATransition)
        }
        root?.layer.removeAnimation(forKey: Self.fadeKey)
        overlay.layer.removeAnimation(forKey: Self.fadeKey)
    }

    // MARK: - Animation

    func restartAnimation() {
        startAnimation(restarting: true)
    }

    private func startAnimation(restarting: Bool) {
        guard let root, !Self.isReduceMotionEnabled() else { return animation.stop() }
        let isRightToLeft = root.effectiveUserInterfaceLayoutDirection == .rightToLeft
        if restarting {
            animation.start(appearance.animation, isRightToLeft: isRightToLeft)
        } else {
            animation.startIfChanged(appearance.animation, isRightToLeft: isRightToLeft)
        }
    }
}
