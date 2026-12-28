import Foundation

enum MainThread {
    /// Runs `work` at once on the main thread, otherwise schedules it there.
    ///
    /// For callbacks UIKit delivers on whatever thread the app used: key-value observing and
    /// `deinit`. Assuming the main actor there would turn the app's mistake into a crash.
    static func run(_ work: @escaping @MainActor @Sendable () -> Void) {
        if Thread.isMainThread {
            MainActor.assumeIsolated { work() }
        } else {
            DispatchQueue.main.async { MainActor.assumeIsolated { work() } }
        }
    }
}
