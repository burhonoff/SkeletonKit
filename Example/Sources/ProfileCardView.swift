import SkeletonKit
import UIKit

final class ProfileCardView: UIView {
    private static let avatarSize: CGFloat = 72

    private let avatarView = UIImageView()
    private let nameLabel = UILabel()
    private let bioLabel = UILabel()
    private let followButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        configureViews()
        configureSkeleton()
        configureLayout()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func configure(with profile: Profile) {
        avatarView.image = UIImage(systemName: "person.crop.circle.fill")
        nameLabel.text = profile.name
        bioLabel.text = profile.bio
    }

    private func configureSkeleton() {
        avatarView.skeleton.shape = .circle
        nameLabel.skeleton.lastLineWidth = 0.7
        bioLabel.skeleton.lines = 2
        bioLabel.skeleton.lastLineWidth = 0.6
    }

    private func configureViews() {
        backgroundColor = .secondarySystemBackground
        layer.cornerRadius = 16

        nameLabel.font = .preferredFont(forTextStyle: .headline)
        bioLabel.font = .preferredFont(forTextStyle: .subheadline)
        bioLabel.textColor = .secondaryLabel
        bioLabel.numberOfLines = 0
        [nameLabel, bioLabel].forEach { $0.adjustsFontForContentSizeCategory = true }
        followButton.setTitle("Follow", for: .normal)
    }

    private func configureLayout() {
        let textStack = UIStackView(arrangedSubviews: [nameLabel, bioLabel, followButton])
        textStack.axis = .vertical
        textStack.spacing = 8

        let content = UIStackView(arrangedSubviews: [avatarView, textStack])
        content.spacing = 16
        content.alignment = .top
        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)

        NSLayoutConstraint.activate([
            avatarView.widthAnchor.constraint(equalToConstant: Self.avatarSize),
            avatarView.heightAnchor.constraint(equalToConstant: Self.avatarSize),
            content.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            content.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16)
        ])
    }
}
