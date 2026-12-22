import UIKit

/// Renderer: one gradient layer with one shape mask for all blocks. Also blocks touches,
/// represents the loading state for VoiceOver and reports environment changes to the session.
@MainActor
final class SkeletonOverlayView: UIView {
    private static let fadeDuration: TimeInterval = 0.25

    /// `nil` once the overlay is being dismissed.
    weak var session: SkeletonSession?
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
            path.addRoundedRect(
                in: figure.rect,
                cornerWidth: figure.cornerRadius,
                cornerHeight: figure.cornerRadius
            )
        }
        withoutImplicitAnimations {
            gradientLayer.frame = bounds
            maskLayer.frame = gradientLayer.bounds
            maskLayer.path = path
        }
        updateLayerColors()
    }

    func setColors(base: UIColor, highlight: UIColor) {
        baseColor = base
        highlightColor = highlight
        updateLayerColors()
    }

    func dismiss(animated: Bool) {
        session = nil
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        guard animated, window != nil else {
            removeFromSuperview()
            return
        }
        UIView.animate(
            withDuration: Self.fadeDuration,
            delay: 0,
            options: .beginFromCurrentState,
            animations: { self.alpha = 0 },
            completion: { _ in self.removeFromSuperview() }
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
        gradientLayer.startPoint = CGPoint(x: 0, y: 0.5)
        gradientLayer.endPoint = CGPoint(x: 1, y: 0.5)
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
        withoutImplicitAnimations { gradientLayer.colors = [base, highlight, base] }
    }

    private func withoutImplicitAnimations(_ changes: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        changes()
        CATransaction.commit()
    }
}
