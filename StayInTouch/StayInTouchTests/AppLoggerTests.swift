//
//  AppLoggerTests.swift
//  StayInTouchTests
//

import XCTest
@testable import StayInTouch

final class AppLoggerTests: XCTestCase {
    private let diskFull = NSError(
        domain: NSCocoaErrorDomain, code: NSFileWriteOutOfSpaceError,
        userInfo: [NSLocalizedDescriptionKey: "/Users/sample/backup.json"]
    )

    /// The summary is readable in an installed build's log (#595), so it says
    /// which error it was and never its description, which can name a file.
    func testPublicSummary_isDomainAndCode() {
        XCTAssertEqual(AppLogger.publicSummary(of: diskFull), "NSCocoaErrorDomain 640")
    }

    func testPublicSummary_repositoryError_namesTheErrorItWraps() {
        XCTAssertEqual(
            AppLogger.publicSummary(of: RepositoryError.saveFailed(entity: "Person", underlying: diskFull)),
            "save Person, NSCocoaErrorDomain 640"
        )
        XCTAssertEqual(
            AppLogger.publicSummary(of: RepositoryError.deleteFailed(entity: "Group", id: UUID(), underlying: diskFull)),
            "delete Group, NSCocoaErrorDomain 640"
        )
    }
}
