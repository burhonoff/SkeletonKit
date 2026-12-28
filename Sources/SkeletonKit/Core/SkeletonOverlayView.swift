import UIKit

/// Renderer: one gradient layer with one shape mask for all blocks. Also blocks touches,
/// represents the loading state for VoiceOver and reports environment changes to the session.
@MainActor
final class SkeletonOverlayView: UIView {
    static let fadeDuration: TimeInterval = 0.25

    /// `nil` once the overlay is being dismissed.
    weak var session: SkeletonSession?
    /// The overlay is fading out and removes itself when done.
    private(set) var isDismissing = false
    /// The view this overlay covers.
    private(set) weak var target: UIView?

    let gradientLayer = CAGradientLayer()
    let maskLayer = CAShapeLayer()

    private var baseColor: UIColor = .clear
    private var highlightColor: UIColor = .clear

    init(target: UIView) {
        self.target = target
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        configureLayers()
        configureAccessibility()
        observeEnvironment()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - Rendering

    /// - Parameter figures: Figures in overlay coordinates.
    func render(_ figures: [SkeletonFigure]) {
        let path = CGMutablePath()
        for figure in figures {
            path.addPath(Self.path(of: figure))
        }
        CATransaction.withoutImplicitAnimations {
            gradientLayer.frame = bounds
            maskLayer.frame = gradientLayer.bounds
            maskLayer.path = path
        }
        updateLayerColors()
    }

    /// Before iOS 16 there is no path intersection, and rounded containers do not cut the blocks.
    private static func path(of figure: SkeletonFigure) -> CGPath {
        let path = CGPath(
            roundedRect: figure.rect,
            cornerWidth: figure.cornerRadius,
            cornerHeight: figure.cornerRadius,
            transform: nil
        )
        guard #available(iOS 16.0, *) else { return path }
        return figure.clips.reduce(path) { path, clip in
            let container = UIBezierPath(
                roundedRect: clip.rect,
                byRoundingCorners: UIRectCorner(rawValue: clip.corners.rawValue),
                cornerRadii: CGSize(width: clip.cornerRadius, height: clip.cornerRadius)
            )
            return path.intersection(container.cgPath)
        }
    }

    func setColors(base: UIColor, highlight: UIColor) {
        baseColor = base
        highlightColor = highlight
        updateLayerColors()
    }

    /// - Parameter completion: Called when the blocks are no longer visible.
    func dismiss(animated: Bool, completion: @escaping () -> Void) {
        session = nil
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        guard animated, window != nil else {
            removeFromSuperview()
            completion()
            return
        }
        isDismissing = true
        UIView.animate(
            withDuration: Self.fadeDuration,
            delay: 0,
            options: .beginFromCurrentState,
            animations: { self.alpha = 0 },
            completion: { _ in
                self.removeFromSuperview()
                completion()
            }
        )
    }

    // MARK: - Environment

    override func layoutSubviews() {
        super.layoutSubviews()
        session?.refresh()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        // Core Animation drops animations of layers that leave the window.
        session?.restartAnimation()
        setNeedsLayout()
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previous) {
            updateLayerColors()
        }
        if traitCollection.preferredContentSizeCategory != previous?.preferredContentSizeCategory {
            setNeedsLayout()
        }
        if traitCollection.layoutDirection != previous?.layoutDirection {
            session?.restartAnimation()
            setNeedsLayout()
        }
    }

    @objc private func animationEnvironmentChanged() {
        session?.restartAnimation()
    }

    // MARK: - Touches

    /// Ignored views stay visible, so they keep receiving touches.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let hit = super.hitTest(point, with: event) else { return nil }
        guard let target else { return hit }
        return hitIgnoredView(in: target, at: convert(point, to: target), with: event) ?? hit
    }

    /// Cells and section headers are skipped: placeholders have no data to act on.
    private func hitIgnoredView(in view: UIView, at point: CGPoint, with event: UIEvent?) -> UIView? {
        let isListItem = view is UITableViewCell || view is UITableViewHeaderFooterView
            || view is UICollectionReusableView
        guard !isListItem, !(view is SkeletonOverlayView), !view.isHidden, view.alpha > 0,
              view.isUserInteractionEnabled, view.point(inside: point, with: event) else { return nil }
        // A view that contains the overlay would send the touch back here.
        if SkeletonCollector.isIgnored(view), !isDescendant(of: view) {
            return view.hitTest(point, with: event)
        }
        for subview in view.subviews.reversed() {
            let point = view.convert(point, to: subview)
            if let hit = hitIgnoredView(in: subview, at: point, with: event) { return hit }
        }
        return nil
    }

    /// Stops recognizers of the covered view, such as a tap on a card or a table's pan.
    /// Recognizers further up, such as an outer scroll view or the back swipe, keep working.
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard session != nil, let target, let view = gestureRecognizer.view else { return true }
        return !view.isDescendant(of: target)
    }

    // Not calling super keeps touches from travelling up the responder chain to the covered view.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {}
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {}
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {}
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {}

    // MARK: - Private

    private func configureLayers() {
        gradientLayer.setAxis(.horizontal)
        gradientLayer.locations = ShimmerAnimator.before
        gradientLayer.mask = maskLayer
        layer.addSublayer(gradientLayer)
    }

    private func configureAccessibility() {
        isAccessibilityElement = true
        accessibilityTraits = .updatesFrequently
        accessibilityLabel = Self.loadingText
    }

    static var loadingText: String {
        NSLocalizedString("skeleton.loading", bundle: .module, value: "Loading", comment: "VoiceOver: content is loading")
    }

    private func observeEnvironment() {
        let names: [Notification.Name] = [
            UIApplication.willEnterForegroundNotification,
            UIScene.willEnterForegroundNotification,
            UIAccessibility.reduceMotionStatusDidChangeNotification
        ]
        for name in names {
            NotificationCenter.default.addObserver(
                self, selector: #selector(animationEnvironmentChanged), name: name, object: nil
            )
        }
    }

    private func updateLayerColors() {
        let base = baseColor.resolvedColor(with: traitCollection).cgColor
        let highlight = highlightColor.resolvedColor(with: traitCollection).cgColor
        CATransaction.withoutImplicitAnimations { gradientLayer.colors = [base, highlight, base] }
    }
}
