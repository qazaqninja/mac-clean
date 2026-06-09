import XCTest
@testable import MacClean

final class LeftoverFinderTests: XCTestCase {
    private let bundleID = "com.example.SuperEditor"
    private let appName = "SuperEditor"

    private func tier(_ entry: String, kind: LeftoverKind = .applicationSupport) -> LeftoverMatchTier? {
        LeftoverFinder.matchTier(
            entryName: entry, bundleID: bundleID, appName: appName, kind: kind
        )
    }

    func testExactBundleIDMatch() {
        XCTAssertEqual(tier("com.example.SuperEditor"), .exactBundleID)
        XCTAssertEqual(tier("com.example.SuperEditor", kind: .containers), .exactBundleID)
    }

    func testBundleIDPrefixMatch() {
        XCTAssertEqual(tier("ABC123XYZ.com.example.SuperEditor", kind: .groupContainers), .bundleIDPrefix)
        XCTAssertEqual(tier("com.example.SuperEditor.helper.plist", kind: .launchAgents), .bundleIDPrefix)
    }

    func testNameMatch() {
        XCTAssertEqual(tier("SuperEditor"), .nameMatch)
        XCTAssertEqual(tier("supereditor", kind: .caches), .nameMatch)
    }

    func testNameMatchNeverInsideContainers() {
        XCTAssertNil(tier("SuperEditor", kind: .containers))
        XCTAssertNil(tier("SuperEditor", kind: .groupContainers))
        XCTAssertNil(tier("SuperEditor", kind: .launchAgents))
        XCTAssertNil(tier("SuperEditor", kind: .launchDaemons))
    }

    func testUnrelatedEntriesDoNotMatch() {
        XCTAssertNil(tier("com.other.App"))
        XCTAssertNil(tier("SuperEditing"))  // not an exact name match
        XCTAssertNil(tier("Super"))
    }

    func testStoplistBlocksCommonWords() {
        // An app literally named "Mail" must not match the "Mail" folder.
        XCTAssertNil(LeftoverFinder.matchTier(
            entryName: "Mail", bundleID: nil, appName: "Mail", kind: .applicationSupport
        ))
        XCTAssertNil(LeftoverFinder.matchTier(
            entryName: "Google", bundleID: nil, appName: "Google", kind: .applicationSupport
        ))
    }

    func testShortNamesNeverNameMatch() {
        XCTAssertNil(LeftoverFinder.matchTier(
            entryName: "Arc", bundleID: nil, appName: "Arc", kind: .applicationSupport
        ))
    }

    func testNilBundleIDStillAllowsGuardedNameMatch() {
        XCTAssertEqual(LeftoverFinder.matchTier(
            entryName: "SuperEditor", bundleID: nil, appName: "SuperEditor",
            kind: .applicationSupport
        ), .nameMatch)
    }
}
