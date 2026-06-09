import XCTest
@testable import MacClean

final class SafetyEngineTests: XCTestCase {
    let engine = SafetyEngine()
    let home = SafetyRules.homePath

    private func classify(_ path: String, suggested: RiskLevel = .review) -> RiskLevel {
        engine.classify(URL(fileURLWithPath: path), suggested: suggested)
    }

    // MARK: - Forbidden roots and user data

    func testSystemRootsAreForbidden() {
        for path in ["/", "/System", "/System/Library/Kernels", "/usr", "/usr/bin/ls",
                     "/bin", "/sbin", "/etc/hosts", "/private/etc", "/Library/Apple"] {
            XCTAssertEqual(classify(path), .forbidden, path)
        }
    }

    func testHomeAndPersonalFoldersAreForbidden() {
        for path in [home, home + "/Library", home + "/Documents", home + "/Desktop",
                     home + "/Downloads", home + "/Pictures", home + "/Movies", home + "/Music"] {
            XCTAssertEqual(classify(path), .forbidden, path)
        }
    }

    func testAncestorsOfHomeAreForbidden() {
        XCTAssertEqual(classify("/Users"), .forbidden)
    }

    func testLibraryScaffoldingNodesAreForbiddenButContentsAreNot() {
        XCTAssertEqual(classify(home + "/Library/Caches"), .forbidden)
        XCTAssertEqual(classify(home + "/Library/Preferences"), .forbidden)
        XCTAssertEqual(classify(home + "/Library/Containers"), .forbidden)
        // Contents of caches are safe, not forbidden.
        XCTAssertEqual(classify(home + "/Library/Caches/com.example.app"), .safe)
    }

    func testICloudDriveIsForbidden() {
        XCTAssertEqual(classify(home + "/Library/Mobile Documents"), .forbidden)
        XCTAssertEqual(classify(home + "/Library/Mobile Documents/com~apple~CloudDocs/file.txt"), .forbidden)
    }

    func testPhotosLibraryIsForbidden() {
        XCTAssertEqual(classify(home + "/Pictures/Photos Library.photoslibrary"), .forbidden)
        XCTAssertEqual(classify(home + "/Pictures/Photos Library.photoslibrary/originals/x.jpg"), .forbidden)
    }

    func testTimeMachineBackupsAreForbidden() {
        XCTAssertEqual(classify("/Volumes/Backup/Backups.backupdb"), .forbidden)
        XCTAssertEqual(classify("/Volumes/Backup/Backups.backupdb/MyMac/2024/file"), .forbidden)
    }

    func testVolumeRootsAreForbidden() {
        XCTAssertEqual(classify("/Volumes"), .forbidden)
        XCTAssertEqual(classify("/Volumes/External"), .forbidden)
    }

    // MARK: - Mail: store forbidden, downloads cache not

    func testMailStoreForbiddenButMailDownloadsIsNot() {
        let container = home + "/Library/Containers/com.apple.mail/Data/Library"
        XCTAssertEqual(classify(container + "/Mail"), .forbidden)
        XCTAssertEqual(classify(container + "/Mail/V10/INBOX.mbox"), .forbidden)
        // "Mail Downloads" must NOT be swallowed by the "Mail" prefix.
        XCTAssertEqual(classify(container + "/Mail Downloads/attachment.pdf"), .review)
    }

    // MARK: - Safe allowlist

    func testCacheAndLogContentsAreSafe() {
        XCTAssertEqual(classify(home + "/Library/Caches/com.example.app/data.db"), .safe)
        XCTAssertEqual(classify("/Library/Caches/com.example.daemon"), .safe)
        XCTAssertEqual(classify(home + "/Library/Logs/app.log"), .safe)
        XCTAssertEqual(classify("/Library/Logs/DiagnosticReports/crash.ips"), .safe)
    }

    func testXcodeArtifactsAreSafe() {
        // Note: the bare DerivedData root is deliberately NOT asserted .safe here.
        // When the test host runs, MacClean.app lives inside DerivedData, so the
        // engine correctly forbids deleting that root (ancestor of the running
        // bundle — see testOwnBundleAncestorIsForbidden). In production the app
        // lives in /Applications and the root classifies .safe.
        XCTAssertEqual(classify(home + "/Library/Developer/Xcode/DerivedData/MyApp-abc"), .safe)
        XCTAssertEqual(classify(home + "/Library/Developer/Xcode/iOS DeviceSupport/17.0"), .safe)
        XCTAssertEqual(classify(home + "/Library/Developer/CoreSimulator/Caches/dyld"), .safe)
    }

    func testOwnBundleAncestorIsForbidden() {
        // The engine must never delete a folder that contains the running app.
        let bundlePath = Bundle.main.bundleURL.standardizedFileURL
            .path(percentEncoded: false)
        XCTAssertEqual(classify(bundlePath), .forbidden)
        let parent = Bundle.main.bundleURL.deletingLastPathComponent()
            .path(percentEncoded: false)
        XCTAssertEqual(classify(parent), .forbidden)
    }

    func testTrashContentsAreSafeButTrashItselfIsNot() {
        XCTAssertEqual(classify(home + "/.Trash"), .forbidden)
        XCTAssertEqual(classify(home + "/.Trash/old-file.zip"), .safe)
    }

    func testVolumeTrashes() {
        // Scaffolding dirs are protected…
        XCTAssertEqual(classify("/Volumes/External/.Trashes"), .forbidden)
        XCTAssertEqual(classify("/Volumes/External/.Trashes/501"), .forbidden)
        // …their contents are cleanable.
        XCTAssertEqual(classify("/Volumes/External/.Trashes/501/old.dmg"), .safe)
    }

    func testUnambiguousDevMarkersAreSafe() {
        XCTAssertEqual(classify(home + "/code/myproject/node_modules"), .safe)
        XCTAssertEqual(classify(home + "/code/myproject/node_modules/lodash/index.js"), .safe)
        XCTAssertEqual(classify(home + "/code/pyproj/__pycache__"), .safe)
    }

    func testGenericBuildDirNamesStayAtReview() {
        XCTAssertEqual(classify(home + "/code/myproject/build"), .review)
        XCTAssertEqual(classify(home + "/code/myproject/dist"), .review)
        XCTAssertEqual(classify(home + "/code/rustproj/target"), .review)
    }

    // MARK: - Suggested-risk interplay

    func testUnknownTerritoryNeverClassifiesSafeEvenIfScannerSuggestsIt() {
        XCTAssertEqual(classify(home + "/Movies/render-output.mov", suggested: .safe), .review)
    }

    func testRiskyIsNeverLowered() {
        XCTAssertEqual(classify(home + "/Library/Caches/com.example.app", suggested: .risky), .risky)
    }

    func testForbiddenSuggestionIsNeverLowered() {
        XCTAssertEqual(classify(home + "/Library/Caches/com.example.app", suggested: .forbidden), .forbidden)
    }

    // MARK: - Exclusions

    func testUserExclusionsAreForbidden() {
        let excluding = SafetyEngine(exclusions: [home + "/code/precious"])
        let url = { (p: String) in URL(fileURLWithPath: p) }
        // The exclusion itself and anything inside it.
        XCTAssertEqual(excluding.classify(url(home + "/code/precious")), .forbidden)
        XCTAssertEqual(excluding.classify(url(home + "/code/precious/node_modules")), .forbidden)
        // An ancestor whose deletion would take the exclusion with it.
        XCTAssertEqual(excluding.classify(url(home + "/code")), .forbidden)
        // Unrelated paths are untouched.
        XCTAssertEqual(excluding.classify(url(home + "/code/precious-other/node_modules")), .safe)
    }

    func testTrailingSlashesAreNormalized() {
        XCTAssertEqual(classify(home + "/Library/Caches/"), .forbidden)
        let excluding = SafetyEngine(exclusions: [home + "/code/precious/"])
        XCTAssertEqual(
            excluding.classify(URL(fileURLWithPath: home + "/code/precious/file")),
            .forbidden
        )
    }
}
