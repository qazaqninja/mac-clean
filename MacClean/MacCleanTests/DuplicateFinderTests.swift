import XCTest
@testable import MacClean

final class DuplicateFinderTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DuplicateFinderTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    @discardableResult
    private func makeFile(_ name: String, content: Data) throws -> URL {
        let url = tempDir.appendingPathComponent(name)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try content.write(to: url)
        return url
    }

    private func scan(minimumSize: Int64 = 1) async throws -> [DuplicateGroup] {
        var configuration = DuplicateFinder.Configuration(roots: [tempDir])
        configuration.minimumSizeBytes = minimumSize
        return try await DuplicateFinder.findDuplicates(
            configuration: configuration, onProgress: { _ in }
        )
    }

    func testFindsIdenticalFiles() async throws {
        let payload = Data(repeating: 0xAB, count: 2_000_000)
        try makeFile("a/original.bin", content: payload)
        try makeFile("b/copy.bin", content: payload)
        try makeFile("unique.bin", content: Data(repeating: 0xCD, count: 2_000_000))

        let groups = try await scan()
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].members.count, 2)
        XCTAssertEqual(groups[0].fileSize, 2_000_000)
        XCTAssertEqual(groups[0].wastedBytes, 2_000_000)
    }

    func testSameSizeDifferentContentIsNotDuplicate() async throws {
        // Same size, same first megabyte — only the full hash can tell.
        var first = Data(repeating: 0x11, count: 2_000_000)
        var second = first
        first[1_999_999] = 0x22
        second[1_999_999] = 0x33
        try makeFile("first.bin", content: first)
        try makeFile("second.bin", content: second)

        let groups = try await scan()
        XCTAssertTrue(groups.isEmpty)
    }

    func testHardlinksAreNotDuplicates() async throws {
        let payload = Data(repeating: 0x55, count: 1_500_000)
        let original = try makeFile("hardlinked.bin", content: payload)
        let link = tempDir.appendingPathComponent("link.bin")
        try FileManager.default.linkItem(at: original, to: link)

        let groups = try await scan()
        XCTAssertTrue(groups.isEmpty, "a hardlink shares storage — deleting it frees nothing")
    }

    func testMinimumSizeFilters() async throws {
        let payload = Data(repeating: 0x77, count: 1000)
        try makeFile("small1.bin", content: payload)
        try makeFile("small2.bin", content: payload)

        let groups = try await scan(minimumSize: 1_000_000)
        XCTAssertTrue(groups.isEmpty)
    }

    func testThreeWayDuplicates() async throws {
        let payload = Data((0..<1_200_000).map { UInt8($0 % 251) })
        try makeFile("one.dat", content: payload)
        try makeFile("two.dat", content: payload)
        try makeFile("nested/three.dat", content: payload)

        let groups = try await scan()
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].members.count, 3)
        XCTAssertEqual(groups[0].wastedBytes, Int64(payload.count) * 2)
    }
}
