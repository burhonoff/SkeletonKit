import QuartzCore

extension CATransaction {
    /// Applies layer changes at once, without the default Core Animation transitions.
    static func withoutImplicitAnimations(_ changes: () -> Void) {
        begin()
        setDisableActions(true)
        changes()
        commit()
    }
}
