import UIKit

/// Temporarily feeds a list with placeholder cells.
///
/// Lists keep `dataSource` and `delegate` weakly, so the session owns the adapter.
/// The adapter refers to the list and to the original objects weakly.
@MainActor
protocol ListAdapter: AnyObject {
    /// Called for each placeholder cell before the list measures it.
    var prepareCell: ((UIView) -> Void)? { get set }
    func install()
    /// Puts the originals back unless the app has assigned something else meanwhile.
    func uninstall()
}

@MainActor
final class TableListAdapter: NSObject, ListAdapter, UITableViewDataSource, UITableViewDelegate {
    var prepareCell: ((UIView) -> Void)?

    private weak var tableView: UITableView?
    private weak var originalDataSource: UITableViewDataSource?
    private weak var originalDelegate: UITableViewDelegate?
    private weak var originalPrefetchDataSource: UITableViewDataSourcePrefetching?
    private let cellClass: UITableViewCell.Type
    private let count: Int
    private let reuseIdentifier: String

    init(tableView: UITableView, cellClass: UITableViewCell.Type, count: Int) {
        self.tableView = tableView
        self.cellClass = cellClass
        self.count = max(0, count)
        reuseIdentifier = "SkeletonKit.\(NSStringFromClass(cellClass))"
    }

    func install() {
        guard let tableView else { return }
        originalDataSource = tableView.dataSource
        originalDelegate = tableView.delegate
        // The app must not be asked to prefetch rows its model does not have.
        originalPrefetchDataSource = tableView.prefetchDataSource
        tableView.prefetchDataSource = nil
        tableView.register(cellClass, forCellReuseIdentifier: reuseIdentifier)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.reloadData()
    }

    func uninstall() {
        guard let tableView else { return }
        if tableView.dataSource === self { tableView.dataSource = originalDataSource }
        if tableView.delegate === self { tableView.delegate = originalDelegate }
        if tableView.prefetchDataSource == nil { tableView.prefetchDataSource = originalPrefetchDataSource }
        tableView.reloadData()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: reuseIdentifier, for: indexPath)
        prepareCell?(cell)
        return cell
    }
}

@MainActor
final class CollectionListAdapter: NSObject, ListAdapter, UICollectionViewDataSource, UICollectionViewDelegate {
    private static let supplementaryIdentifier = "SkeletonKit.supplementary"

    var prepareCell: ((UIView) -> Void)?

    private weak var collectionView: UICollectionView?
    private weak var originalDataSource: UICollectionViewDataSource?
    private weak var originalDelegate: UICollectionViewDelegate?
    private weak var originalPrefetchDataSource: UICollectionViewDataSourcePrefetching?
    private let cellClass: UICollectionViewCell.Type
    private let count: Int
    private let reuseIdentifier: String

    init(collectionView: UICollectionView, cellClass: UICollectionViewCell.Type, count: Int) {
        self.collectionView = collectionView
        self.cellClass = cellClass
        self.count = max(0, count)
        reuseIdentifier = "SkeletonKit.\(NSStringFromClass(cellClass))"
    }

    func install() {
        guard let collectionView else { return }
        originalDataSource = collectionView.dataSource
        originalDelegate = collectionView.delegate
        // The app must not be asked to prefetch rows its model does not have.
        originalPrefetchDataSource = collectionView.prefetchDataSource
        collectionView.prefetchDataSource = nil
        collectionView.register(cellClass, forCellWithReuseIdentifier: reuseIdentifier)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.reloadData()
    }

    func uninstall() {
        guard let collectionView else { return }
        if collectionView.dataSource === self { collectionView.dataSource = originalDataSource }
        if collectionView.delegate === self { collectionView.delegate = originalDelegate }
        if collectionView.prefetchDataSource == nil { collectionView.prefetchDataSource = originalPrefetchDataSource }
        collectionView.reloadData()
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { count }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: reuseIdentifier, for: indexPath)
        prepareCell?(cell)
        return cell
    }

    /// A layout with headers or footers crashes if the data source returns no view for them.
    func collectionView(
        _ collectionView: UICollectionView,
        viewForSupplementaryElementOfKind kind: String,
        at indexPath: IndexPath
    ) -> UICollectionReusableView {
        collectionView.register(
            UICollectionReusableView.self,
            forSupplementaryViewOfKind: kind,
            withReuseIdentifier: Self.supplementaryIdentifier
        )
        return collectionView.dequeueReusableSupplementaryView(
            ofKind: kind, withReuseIdentifier: Self.supplementaryIdentifier, for: indexPath
        )
    }
}
