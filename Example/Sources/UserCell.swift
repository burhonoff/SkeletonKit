import SkeletonKit
import UIKit

final class UserCell: UITableViewCell {
    static let reuseIdentifier = "UserCell"
    private static let avatarSize: CGFloat = 44

    private let avatarView = UIImageView()
    private let nameLabel = UILabel()
    private let statusLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        configureViews()
        configureLayout()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func configure(with user: User) {
        avatarView.image = UIImage(systemName: "person.circle")
        nameLabel.text = user.name
        statusLabel.text = user.status
    }

    private func configureViews() {
        avatarView.skeleton.shape = .circle
        nameLabel.font = .preferredFont(forTextStyle: .body)
        statusLabel.font = .preferredFont(forTextStyle: .footnote)
        statusLabel.textColor = .secondaryLabel
        [nameLabel, statusLabel].forEach { $0.adjustsFontForContentSizeCategory = true }
        statusLabel.skeleton.lastLineWidth = 0.5
    }

    private func configureLayout() {
        let textStack = UIStackView(arrangedSubviews: [nameLabel, statusLabel])
        textStack.axis = .vertical
        textStack.spacing = 4

        let content = UIStackView(arrangedSubviews: [avatarView, textStack])
        content.spacing = 12
        content.alignment = .center
        content.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(content)

        NSLayoutConstraint.activate([
            avatarView.widthAnchor.constraint(equalToConstant: Self.avatarSize),
            avatarView.heightAnchor.constraint(equalToConstant: Self.avatarSize),
            content.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            content.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            content.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10)
        ])
    }
}
