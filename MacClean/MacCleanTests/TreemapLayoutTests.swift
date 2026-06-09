import XCTest
@testable import MacClean

final class TreemapLayoutTests: XCTestCase {
    private let canvas = CGRect(x: 0, y: 0, width: 400, height: 300)

    func testEmptyInput() {
        XCTAssertEqual(TreemapLayout.layout(values: [], in: canvas), [])
    }

    func testSingleValueFillsRect() {
        let rects = TreemapLayout.layout(values: [42], in: canvas)
        XCTAssertEqual(rects.count, 1)
        XCTAssertEqual(rects[0].width, canvas.width, accuracy: 0.01)
        XCTAssertEqual(rects[0].height, canvas.height, accuracy: 0.01)
    }

    func testAreasAreProportionalToValues() {
        let values: [Double] = [60, 30, 10]
        let rects = TreemapLayout.layout(values: values, in: canvas)
        let totalArea = canvas.width * canvas.height
        for (value, rect) in zip(values, rects) {
            let expected = totalArea * CGFloat(value / 100)
            XCTAssertEqual(rect.width * rect.height, expected, accuracy: totalArea * 0.001,
                           "value \(value)")
        }
    }

    func testTilesExactlyCoverTotalArea() {
        let values: [Double] = [50, 22, 11, 8, 5, 2, 1, 0.5, 0.5]
        let rects = TreemapLayout.layout(values: values, in: canvas)
        let sum = rects.reduce(CGFloat(0)) { $0 + $1.width * $1.height }
        XCTAssertEqual(sum, canvas.width * canvas.height,
                       accuracy: canvas.width * canvas.height * 0.001)
    }

    func testAllRectsStayInsideBounds() {
        let values: [Double] = (1...40).map { Double($0 * $0) }.reversed()
        let rects = TreemapLayout.layout(values: values, in: canvas)
        for rect in rects {
            XCTAssertTrue(canvas.insetBy(dx: -0.01, dy: -0.01).contains(rect),
                          "rect \(rect) escapes \(canvas)")
        }
    }

    func testRectsDoNotOverlap() {
        let values: [Double] = [40, 25, 15, 10, 6, 4]
        let rects = TreemapLayout.layout(values: values, in: canvas)
        for i in rects.indices {
            for j in rects.indices where i < j {
                let intersection = rects[i].intersection(rects[j])
                let area = intersection.isNull ? 0 : intersection.width * intersection.height
                XCTAssertLessThan(area, 0.5, "rects \(i) and \(j) overlap")
            }
        }
    }

    func testOrderIsPreserved() {
        let values: [Double] = [10, 90, 20]  // deliberately unsorted
        let rects = TreemapLayout.layout(values: values, in: canvas)
        XCTAssertEqual(rects.count, 3)
        let areas = rects.map { $0.width * $0.height }
        // Largest input value should map to the largest area at its index.
        XCTAssertGreaterThan(areas[1], areas[0])
        XCTAssertGreaterThan(areas[1], areas[2])
    }

    func testZeroTotalProducesZeroRects() {
        let rects = TreemapLayout.layout(values: [0, 0], in: canvas)
        XCTAssertEqual(rects, [.zero, .zero])
    }
}
