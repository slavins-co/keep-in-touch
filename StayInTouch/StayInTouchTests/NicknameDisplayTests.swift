//
//  NicknameDisplayTests.swift
//  StayInTouchTests
//
//  Show nicknames setting: name rules and App Group store (#521).
//

import XCTest
@testable import StayInTouch

final class NicknameDisplayTests: XCTestCase {

    private var suiteName = ""
    private var defaults = UserDefaults.standard

    override func setUpWithError() throws {
        try super.setUpWithError()
        suiteName = "NicknameDisplayTests-\(UUID())"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    // MARK: - shownName

    func testShownNameTruthTable() {
        let name = "Margaret Slavin"
        let cases: [(nick: String?, on: String, off: String)] = [
            (nil, name, name),
            ("", name, name),
            ("   ", name, name),
            ("margaret slavin", name, name),
            ("  MARGARET SLAVIN ", name, name),
            ("Mom", "Mom", name),
            ("  Mom ", "Mom", name)
        ]
        for c in cases {
            XCTAssertEqual(PersonNameDisplay.shownName(displayName: name, nickname: c.nick, showsNicknames: true), c.on, "on, nick=\(String(describing: c.nick))")
            XCTAssertEqual(PersonNameDisplay.shownName(displayName: name, nickname: c.nick, showsNicknames: false), c.off, "off, nick=\(String(describing: c.nick))")
        }
    }

    func testShownNameSingleWord() {
        XCTAssertEqual(PersonNameDisplay.shownName(displayName: "Cher", nickname: "cher", showsNicknames: true), "Cher")
        XCTAssertEqual(PersonNameDisplay.shownName(displayName: "Robert", nickname: "Bob", showsNicknames: true), "Bob")
        XCTAssertEqual(PersonNameDisplay.shownName(displayName: "Robert", nickname: "Bob", showsNicknames: false), "Robert")
    }

    // MARK: - shortName

    func testShortNameTruthTable() {
        let name = "Margaret Ann Slavin"
        XCTAssertEqual(PersonNameDisplay.shortName(displayName: name, nickname: "Mom", showsNicknames: true), "Mom")
        XCTAssertEqual(PersonNameDisplay.shortName(displayName: name, nickname: "Mom", showsNicknames: false), "Margaret")
        XCTAssertEqual(PersonNameDisplay.shortName(displayName: name, nickname: nil, showsNicknames: true), "Margaret")
        XCTAssertEqual(PersonNameDisplay.shortName(displayName: name, nickname: "  ", showsNicknames: true), "Margaret")
        XCTAssertEqual(PersonNameDisplay.shortName(displayName: name, nickname: "MARGARET ANN SLAVIN", showsNicknames: true), "Margaret")
    }

    func testShortNameSingleWordAndEmpty() {
        XCTAssertEqual(PersonNameDisplay.shortName(displayName: "Cher", nickname: nil, showsNicknames: false), "Cher")
        XCTAssertEqual(PersonNameDisplay.shortName(displayName: "  Ann   Lee ", nickname: nil, showsNicknames: true), "Ann")
        XCTAssertEqual(PersonNameDisplay.shortName(displayName: "", nickname: nil, showsNicknames: true), "")
    }

    // MARK: - Person

    func testPersonDelegates() {
        let person = Person(
            identity: Person.Identity(id: UUID(), displayName: "Margaret Slavin", nickname: "Mom", initials: "MS", avatarColor: "#FF6B6B"),
            cadenceId: UUID(),
            groupIds: [],
            isPaused: false,
            isTracked: true,
            touchState: Person.TouchState(cadenceAddedAt: Date()),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: Date(), modifiedAt: Date(), sortOrder: 0)
        )
        XCTAssertEqual(person.shownName(showsNicknames: true), "Mom")
        XCTAssertEqual(person.shownName(showsNicknames: false), "Margaret Slavin")
        XCTAssertEqual(person.shortName(showsNicknames: true), "Mom")
        XCTAssertEqual(person.shortName(showsNicknames: false), "Margaret")
    }

    // MARK: - Store

    func testUnsetStoreReadsTrue() {
        XCTAssertTrue(NicknameDisplayStore(defaults: defaults).showsNicknames)
    }

    func testRoundTripIncludingFreshStoreOnSameDefaults() {
        let store = NicknameDisplayStore(defaults: defaults)
        store.showsNicknames = false
        XCTAssertFalse(store.showsNicknames)
        XCTAssertFalse(NicknameDisplayStore(defaults: defaults).showsNicknames)
        store.showsNicknames = true
        XCTAssertTrue(NicknameDisplayStore(defaults: defaults).showsNicknames)
    }

    func testKey() {
        XCTAssertEqual(NicknameDisplayStore.key, "showNicknames")
    }
}
