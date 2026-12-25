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
        session.installList(TableListAdapter(tableView: self, cellClass: cell, rows: count))
        session.present(animated: animated)
    }

    /// Fills the table with several sections of placeholder rows and shows a skeleton over them.
    ///
    /// Works like `showSkeleton(cell:count:)`. The header height comes from
    /// `sectionHeaderHeight` or Auto Layout: the delegate is not asked for it.
    /// - Parameters:
    ///   - sections: Number of sections.
    ///   - header: Section header class built in code. `nil` for sections without a header.
    ///   - cell: Cell class built in code. The library registers both classes itself.
    ///   - rows: Number of placeholder rows in each section.
    ///   - animated: Cross-fades from the content to the blocks when `true`.
    func showSkeleton<Cell: UITableViewCell>(
        sections: Int,
        header: UITableViewHeaderFooterView.Type? = nil,
        cell: Cell.Type,
        rows: Int,
        animated: Bool = true
    ) {
        let session = activateSkeletonSession()
        session.installList(TableListAdapter(
            tableView: self, sections: sections, headerClass: header, cellClass: cell, rows: rows
        ))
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
        session.installList(CollectionListAdapter(collectionView: self, cellClass: cell, items: count))
        session.present(animated: animated)
    }

    /// Fills the collection with several sections of placeholder items and shows a skeleton over them.
    ///
    /// Works like `showSkeleton(cell:count:)`. The layout must reserve space for
    /// the headers, for example with `headerReferenceSize`: the delegate is not asked for it.
    /// - Parameters:
    ///   - sections: Number of sections.
    ///   - header: Section header class built in code. `nil` for sections without a header.
    ///   - cell: Cell class built in code. The library registers both classes itself.
    ///   - items: Number of placeholder items in each section.
    ///   - animated: Cross-fades from the content to the blocks when `true`.
    func showSkeleton<Cell: UICollectionViewCell>(
        sections: Int,
        header: UICollectionReusableView.Type? = nil,
        cell: Cell.Type,
        items: Int,
        animated: Bool = true
    ) {
        let session = activateSkeletonSession()
        session.installList(CollectionListAdapter(
            collectionView: self, sections: sections, headerClass: header, cellClass: cell, items: items
        ))
        session.present(animated: animated)
    }
}
