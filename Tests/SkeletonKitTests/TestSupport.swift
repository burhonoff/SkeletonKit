import UIKit
import XCTest
@testable import SkeletonKit

@MainActor
class SkeletonTestCase: XCTestCase {
    private(set) var window: UIWindow!

    override func setUp() async throws {
        try await super.setUp()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
        window.rootViewController = UIViewController()
        window.isHidden = false
        Skeleton.appearance = Skeleton.Appearance()
        SkeletonSession.isReduceMotionEnabled = { false }
    }

    override func tearDown() async throws {
        window.isHidden = true
        window = nil
        Skeleton.appearance = Skeleton.Appearance()
        SkeletonSession.isReduceMotionEnabled = { UIAccessibility.isReduceMotionEnabled }
        try await super.tearDown()
    }

    var container: UIView { window.rootViewController!.view }

    func makeRoot(in parent: UIView? = nil) -> UIView {
        let root = UIView(frame: CGRect(x: 0, y: 0, width: 300, height: 400))
        (parent ?? container).addSubview(root)
        return root
    }

    func makeLabel(_ text: String?, frame: CGRect, in parent: UIView) -> UILabel {
        let label = UILabel(frame: frame)
        label.text = text
        parent.addSubview(label)
        return label
    }
}

@MainActor
func overlays(in view: UIView) -> [SkeletonOverlayView] {
    view.subviews.compactMap { $0 as? SkeletonOverlayView }
}

@MainActor
func maskBounds(of view: UIView) -> CGRect {
    view.skeletonSession?.overlay.maskLayer.path?.boundingBoxOfPath ?? .null
}

final class TestTableCell: UITableViewCell {
    let title = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        title.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(title)
        NSLayoutConstraint.activate([
            title.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            title.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            title.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            title.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -16)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

final class TestCollectionCell: UICollectionViewCell {
    let image = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        image.frame = contentView.bounds
        image.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(image)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

final class ListSource: NSObject, UITableViewDataSource, UITableViewDelegate, UITableViewDataSourcePrefetching,
    UICollectionViewDataSource, UICollectionViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { 1 }
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        UITableViewCell()
    }
    func tableView(_ tableView: UITableView, prefetchRowsAt indexPaths: [IndexPath]) {}
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { 0 }
    func collectionView(
        _ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        UICollectionViewCell()
    }
}
