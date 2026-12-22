import XCTest
@testable import SkeletonKit

final class SkeletonLayoutTests: XCTestCase {
    private let layout = SkeletonLayout(containerWidth: 300, cornerRadius: 6, lineSpacing: 8)

    private func text(_ frame: CGRect, _ metrics: TextMetrics, shape: SkeletonShape = .automatic) -> SkeletonLeaf {
        SkeletonLeaf(frame: frame, content: .text(metrics), shape: shape)
    }

    func testLineCountFollowsHeightAndFont() {
        let metrics = TextMetrics(lineHeight: 20)
        XCTAssertEqual(SkeletonLayout.lineCount(height: 20.3, metrics: metrics), 1)
        XCTAssertEqual(SkeletonLayout.lineCount(height: 60, metrics: metrics), 3)
        XCTAssertEqual(SkeletonLayout.lineCount(height: 0, metrics: metrics), 1)
    }

    func testLineCountRespectsMaximumAndExplicitValue() {
        XCTAssertEqual(SkeletonLayout.lineCount(height: 100, metrics: TextMetrics(lineHeight: 20, maximumLines: 2)), 2)
        XCTAssertEqual(SkeletonLayout.lineCount(height: 100, metrics: TextMetrics(lineHeight: 20, requestedLines: 3)), 3)
    }

    func testLinesFillFrameWithSpacingAndShortLastLine() {
        let leaf = text(CGRect(x: 10, y: 20, width: 200, height: 40),
                        TextMetrics(lineHeight: 20, requestedLines: 2, lastLineWidth: 0.6))
        let rects = layout.figures(for: leaf).map(\.rect)
        XCTAssertEqual(rects, [
            CGRect(x: 10, y: 20, width: 200, height: 16),
            CGRect(x: 10, y: 44, width: 120, height: 16)
        ])
    }

    func testManyLinesStayInsideSmallFrame() {
        let frame = CGRect(x: 0, y: 0, width: 100, height: 20)
        let rects = layout.figures(for: text(frame, TextMetrics(lineHeight: 20, requestedLines: 5))).map(\.rect)
        XCTAssertEqual(rects.count, 5)
        XCTAssertTrue(rects.allSatisfy { frame.insetBy(dx: -0.01, dy: -0.01).contains($0) && $0.height > 0 })
    }

    func testLastLineAlignment() {
        let frame = CGRect(x: 0, y: 0, width: 100, height: 40)
        func lastX(_ alignment: TextMetrics.HorizontalAlignment) -> CGFloat? {
            layout.figures(for: text(frame, TextMetrics(
                lineHeight: 20, requestedLines: 2, lastLineWidth: 0.5, horizontal: alignment
            ))).last?.rect.minX
        }
        XCTAssertEqual(lastX(.left), 0)
        XCTAssertEqual(lastX(.center), 25)
        XCTAssertEqual(lastX(.right), 50)
    }

    func testLastLineWidthIsClamped() {
        let frame = CGRect(x: 0, y: 0, width: 100, height: 20)
        let figures = layout.figures(for: text(frame, TextMetrics(lineHeight: 20, lastLineWidth: 3)))
        XCTAssertEqual(figures.first?.rect.width, 100)
    }

    func testEmptyTextGetsDefaultSize() {
        let figures = layout.figures(for: text(.zero, TextMetrics(lineHeight: 20)))
        XCTAssertEqual(figures.map(\.rect), [CGRect(x: 0, y: 0, width: 120, height: 20)])
    }

    func testEmptyBlockProducesNothing() {
        XCTAssertTrue(layout.figures(for: SkeletonLeaf(frame: .zero, content: .block)).isEmpty)
    }

    func testShapes() {
        func figure(_ shape: SkeletonShape, own: CGFloat = 0) -> SkeletonFigure? {
            layout.figures(for: SkeletonLeaf(
                frame: CGRect(x: 0, y: 0, width: 100, height: 40), content: .block, shape: shape, ownCornerRadius: own
            )).first
        }
        XCTAssertEqual(figure(.automatic)?.cornerRadius, 6)
        XCTAssertEqual(figure(.automatic, own: 10)?.cornerRadius, 10)
        XCTAssertEqual(figure(.rect, own: 10)?.cornerRadius, 0)
        XCTAssertEqual(figure(.rounded(99))?.cornerRadius, 20)
        XCTAssertEqual(figure(.circle), SkeletonFigure(rect: CGRect(x: 30, y: 0, width: 40, height: 40), cornerRadius: 20))
    }

    func testClipCutsAndDropsFigures() {
        var leaf = SkeletonLeaf(frame: CGRect(x: 0, y: 0, width: 100, height: 40), content: .block)
        leaf.clip = CGRect(x: 0, y: 0, width: 50, height: 40)
        XCTAssertEqual(layout.figures(for: leaf).first?.rect.width, 50)
        leaf.clip = CGRect(x: 200, y: 0, width: 50, height: 40)
        XCTAssertTrue(layout.figures(for: leaf).isEmpty)
    }
}
