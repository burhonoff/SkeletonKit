import UIKit

public extension UIView {

    /// Skeleton settings of this view.
    var skeleton: SkeletonOptions {
        if let options = storedSkeletonOptions { return options }
        let options = SkeletonOptions()
        storedSkeletonOptions = options
        return options
    }

    /// Whether this view currently shows its own skeleton.
    var isSkeletonActive: Bool { skeletonSession != nil }

    /// Hides the content and shows animated placeholder blocks in its place.
    ///
    /// Calling it again recalculates the blocks and applies the current `Skeleton.appearance`.
    /// - Parameter animated: Cross-fades from the content to the blocks when `true`.
    func showSkeleton(animated: Bool = true) {
        activateSkeletonSession().present(animated: animated)
    }

    /// Removes the skeleton and restores the content. Does nothing without an active skeleton.
    /// - Parameter animated: Fades the blocks out when `true`.
    func hideSkeleton(animated: Bool = true) {
        guard let session = skeletonSession else { return }
        skeletonSession = nil
        session.finish(animated: animated)
    }
}

extension UIView {
    @MainActor private enum AssociatedKeys {
        static var options: UInt8 = 0
        static var session: UInt8 = 0
    }

    /// Read-only lookup that, unlike `skeleton`, does not allocate options for every visited view.
    private(set) var storedSkeletonOptions: SkeletonOptions? {
        get { objc_getAssociatedObject(self, &AssociatedKeys.options) as? SkeletonOptions }
        set { objc_setAssociatedObject(self, &AssociatedKeys.options, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }

    /// The view owns its session; the session refers back weakly.
    private(set) var skeletonSession: SkeletonSession? {
        get { objc_getAssociatedObject(self, &AssociatedKeys.session) as? SkeletonSession }
        set { objc_setAssociatedObject(self, &AssociatedKeys.session, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }

    func activateSkeletonSession() -> SkeletonSession {
        if let session = skeletonSession { return session }
        let session = SkeletonSession(root: self)
        skeletonSession = session
        return session
    }
}
