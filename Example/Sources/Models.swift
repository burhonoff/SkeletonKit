import Foundation

struct Profile {
    let name: String
    let bio: String
}

struct User {
    let name: String
    let status: String
}

/// Imitates a network request with a fixed delay.
enum FakeAPI {
    private static let delay: TimeInterval = 2

    static func loadProfile(completion: @escaping (Profile, [User]) -> Void) {
        let profile = Profile(
            name: "Anna Petrova",
            bio: "iOS developer. Writes about UIKit, animation and accessibility."
        )
        let users = (1...20).map { User(name: "Friend \($0)", status: "Online \($0) min ago") }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { completion(profile, users) }
    }
}
