import UIKit

public extension UITableView {
    /// Fills the table with placeholder rows and shows a skeleton over them.
    ///
    /// The data source and delegate are replaced until `hideSkeleton()`. Hide the skeleton
    /// before inserting rows or applying a diffable snapshot.
    /// - Parameters:
    ///   - cell: Cell class built in code. The library registers it itself.
    ///   - count: Number of placeholder rows.
    ///   - animated: Cross-fades from the content to the blocks when `true`.
    func showSkeleton<Cell: UITableViewCell>(cell: Cell.Type, count: Int, animated: Bool = true) {
        let session = activateSkeletonSession()
        session.installList(TableListAdapter(tableView: self, cellClass: cell, count: count))
        session.present(animated: animated)
    }
}

public extension UICollectionView {
    /// Fills the collection with placeholder items and shows a skeleton over them.
    ///
    /// The data source and delegate are replaced until `hideSkeleton()`. Hide the skeleton
    /// before inserting items or applying a diffable snapshot.
    /// - Parameters:
    ///   - cell: Cell class built in code. The library registers it itself.
    ///   - count: Number of placeholder items.
    ///   - animated: Cross-fades from the content to the blocks when `true`.
    func showSkeleton<Cell: UICollectionViewCell>(cell: Cell.Type, count: Int, animated: Bool = true) {
        let session = activateSkeletonSession()
        session.installList(CollectionListAdapter(collectionView: self, cellClass: cell, count: count))
        session.present(animated: animated)
    }
}
