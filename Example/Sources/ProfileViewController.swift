import SkeletonKit
import UIKit

final class ProfileViewController: UIViewController {
    private static let placeholderCount = 8

    private let cardView = ProfileCardView()
    private let tableView = UITableView()
    private var users: [User] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Profile"
        view.backgroundColor = .systemBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .refresh, target: self, action: #selector(reload)
        )
        tableView.register(UserCell.self, forCellReuseIdentifier: UserCell.reuseIdentifier)
        tableView.dataSource = self
        configureLayout()
        reload()
    }

    @objc private func reload() {
        navigationItem.rightBarButtonItem?.isEnabled = false
        cardView.showSkeleton()
        tableView.showSkeleton(cell: UserCell.self, count: Self.placeholderCount)

        FakeAPI.loadProfile { [weak self] profile, users in
            self?.show(profile, users: users)
        }
    }

    private func show(_ profile: Profile, users: [User]) {
        self.users = users
        cardView.configure(with: profile)
        cardView.hideSkeleton(animated: true)
        tableView.hideSkeleton(animated: true)
        navigationItem.rightBarButtonItem?.isEnabled = true
    }

    private func configureLayout() {
        [cardView, tableView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        let guide = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: guide.topAnchor, constant: 16),
            cardView.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -16),
            tableView.topAnchor.constraint(equalTo: cardView.bottomAnchor, constant: 16),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }
}

extension ProfileViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        users.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: UserCell.reuseIdentifier, for: indexPath)
        (cell as? UserCell)?.configure(with: users[indexPath.row])
        return cell
    }
}
