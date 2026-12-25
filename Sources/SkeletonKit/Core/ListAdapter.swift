import UIKit

/// Temporarily feeds a list with placeholder cells.
///
/// Lists keep `dataSource` and `delegate` weakly, so the session owns the adapter.
/// The adapter refers to the list and to the original objects weakly.
@MainActor
protocol ListAdapter: AnyObject {
    /// Called for each placeholder cell and header before the list measures it.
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
    private let sections: Int
    private let headerClass: UITableViewHeaderFooterView.Type?
    private let cellClass: UITableViewCell.Type
    private let rows: Int
    private let reuseIdentifier: String
    private let headerReuseIdentifier: String

    init(
        tableView: UITableView,
        sections: Int = 1,
        headerClass: UITableViewHeaderFooterView.Type? = nil,
        cellClass: UITableViewCell.Type,
        rows: Int
    ) {
        self.tableView = tableView
        self.sections = max(0, sections)
        self.headerClass = headerClass
        self.cellClass = cellClass
        self.rows = max(0, rows)
        reuseIdentifier = "SkeletonKit.\(NSStringFromClass(cellClass))"
        headerReuseIdentifier = "SkeletonKit.header.\(headerClass.map(NSStringFromClass) ?? "")"
    }

    func install() {
        guard let tableView else { return }
        originalDataSource = tableView.dataSource
        originalDelegate = tableView.delegate
        // The app must not be asked to prefetch rows its model does not have.
        originalPrefetchDataSource = tableView.prefetchDataSource
        tableView.prefetchDataSource = nil
        tableView.register(cellClass, forCellReuseIdentifier: reuseIdentifier)
        if let headerClass {
            tableView.register(headerClass, forHeaderFooterViewReuseIdentifier: headerReuseIdentifier)
        }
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

    func numberOfSections(in tableView: UITableView) -> Int { sections }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { rows }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: reuseIdentifier, for: indexPath)
        prepareCell?(cell)
        return cell
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard let header = tableView.dequeueReusableHeaderFooterView(withIdentifier: headerReuseIdentifier) else {
            return nil
        }
        prepareCell?(header)
        return header
    }

    /// Without a header class the table must size section headers as if the method did not exist.
    override func responds(to selector: Selector!) -> Bool {
        if selector == #selector(UITableViewDelegate.tableView(_:viewForHeaderInSection:)), headerClass == nil {
            return false
        }
        return super.responds(to: selector)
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
    private let sections: Int
    private let headerClass: UICollectionReusableView.Type?
    private let cellClass: UICollectionViewCell.Type
    private let items: Int
    private let reuseIdentifier: String
    private let headerReuseIdentifier: String

    init(
        collectionView: UICollectionView,
        sections: Int = 1,
        headerClass: UICollectionReusableView.Type? = nil,
        cellClass: UICollectionViewCell.Type,
        items: Int
    ) {
        self.collectionView = collectionView
        self.sections = max(0, sections)
        self.headerClass = headerClass
        self.cellClass = cellClass
        self.items = max(0, items)
        reuseIdentifier = "SkeletonKit.\(NSStringFromClass(cellClass))"
        headerReuseIdentifier = "SkeletonKit.header.\(headerClass.map(NSStringFromClass) ?? "")"
    }

    func install() {
        guard let collectionView else { return }
        originalDataSource = collectionView.dataSource
        originalDelegate = collectionView.delegate
        // The app must not be asked to prefetch rows its model does not have.
        originalPrefetchDataSource = collectionView.prefetchDataSource
        collectionView.prefetchDataSource = nil
        collectionView.register(cellClass, forCellWithReuseIdentifier: reuseIdentifier)
        if let headerClass {
            collectionView.register(
                headerClass,
                forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
                withReuseIdentifier: headerReuseIdentifier
            )
        }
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

    func numberOfSections(in collectionView: UICollectionView) -> Int { sections }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { items }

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
        if headerClass != nil, kind == UICollectionView.elementKindSectionHeader {
            let header = collectionView.dequeueReusableSupplementaryView(
                ofKind: kind, withReuseIdentifier: headerReuseIdentifier, for: indexPath
            )
            prepareCell?(header)
            return header
        }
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
