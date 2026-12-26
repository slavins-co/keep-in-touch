//
//  ContactsListSectionsTests.swift
//  KeepInTouchTests
//
//  The Contacts tab's derived list (I18: name and nickname search, A-Z
//  sections with "#", paused included), when the system section index
//  shows (P30, #458), and the Add Contacts picker's search and sections.
//

import SwiftUI
import XCTest
@testable import StayInTouch

final class ContactsListSectionsTests: XCTestCase {

    // MARK: - Contacts tab sections

    func testSectionsAreAlphabeticalWithHashForNonLetters() {
        let people = ["bea Lane", "Adam Ash", "42 Club", "Anna Bell", "Ève Roy"].map { makePerson($0) }
        let result = ContactsListViewModel.derive(from: people, query: "")

        XCTAssertEqual(result.sections.map(\.letter), ["A", "B", "E", "#"], "\"#\" goes last, as in the Add Contacts picker")
        XCTAssertEqual(result.sections.first { $0.letter == "A" }?.people.map(\.displayName), ["Adam Ash", "Anna Bell"])
        XCTAssertEqual(result.sections.first { $0.letter == "#" }?.people.map(\.displayName), ["42 Club"])
        XCTAssertEqual(result.people.count, 5)
    }

    /// Accents don't make a section of their own (#591); a letter that isn't
    /// an accented form of another does, in its place in the alphabet.
    func testAccentedNamesJoinTheirLetter() {
        let people = ["Zed", "andy", "Élodie", "Anne", "Łukasz", "Mia", "Liam", "1 Hotline"].map { makePerson($0) }
        let result = ContactsListViewModel.derive(from: people, query: "")
        XCTAssertEqual(result.sections.map(\.letter), ["A", "E", "L", "Ł", "M", "Z", "#"])
    }

    /// あ and ア compare as the same letter; their order must still be fixed.
    func testLettersThatCompareTheSameKeepAFixedOrder() {
        XCTAssertTrue(NameOrder.sectionPrecedes("あ", "ア"))
        XCTAssertFalse(NameOrder.sectionPrecedes("ア", "あ"))
    }

    func testPausedPeopleStayListed() {
        let people = [makePerson("Pat Paused", isPaused: true), makePerson("Ann Active")]
        let result = ContactsListViewModel.derive(from: people, query: "")
        XCTAssertEqual(result.people.map(\.displayName), ["Ann Active", "Pat Paused"])
    }

    func testSearchMatchesNameAndNicknameOnly() {
        let groupId = UUID()
        let people = [
            makePerson("Katherine Bell", nickname: "Kate"),
            makePerson("Sam Work", groupIds: [groupId]),
            makePerson("Jo Smith"),
        ]

        XCTAssertEqual(ContactsListViewModel.derive(from: people, query: "  kate ").people.map(\.displayName), ["Katherine Bell"])
        XCTAssertEqual(ContactsListViewModel.derive(from: people, query: "SMITH").people.map(\.displayName), ["Jo Smith"])
        XCTAssertTrue(ContactsListViewModel.derive(from: people, query: "Friends").sections.isEmpty)
    }

    // MARK: - Section index

    func testIndexHiddenWithOneSectionOrNone() {
        XCTAssertEqual(SectionIndex.visibility(sectionCount: 0), .hidden)
        XCTAssertEqual(SectionIndex.visibility(sectionCount: 1), .hidden)
    }

    func testIndexVisibleWithTwoOrMoreSections() {
        XCTAssertEqual(SectionIndex.visibility(sectionCount: 2), .visible)
        XCTAssertEqual(SectionIndex.visibility(sectionCount: 27), .visible)
    }

    func testIndexHiddenWhenSuppressed() {
        XCTAssertEqual(SectionIndex.visibility(sectionCount: 5, suppressed: true), .hidden)
    }

    // MARK: - Add Contacts picker

    func testPickerSectionsPutHashLast() {
        let contacts = ["Zoe Z", "1 Hotline", "Anna A", "Aaron B"].map { makeContact($0) }
        let sections = NewContactsPickerView.groupedContacts(contacts, searchText: "")
        XCTAssertEqual(sections.map(\.0), ["A", "Z", "#"])
        XCTAssertEqual(sections[0].1.map(\.displayName), ["Aaron B", "Anna A"])
    }

    func testPickerSortsAccentedAndLowercaseNamesByLetter() {
        let contacts = ["Zed", "andy", "Élodie", "Anne"].map { makeContact($0) }
        let sections = NewContactsPickerView.groupedContacts(contacts, searchText: "")
        XCTAssertEqual(sections.map(\.0), ["A", "E", "Z"])
        XCTAssertEqual(sections.flatMap(\.1).map(\.displayName), ["andy", "Anne", "Élodie", "Zed"])
    }

    func testPickerSearchFiltersByNameCaseInsensitively() {
        let contacts = ["Zoe Z", "Anna A", "Hannah H"].map { makeContact($0) }
        let sections = NewContactsPickerView.groupedContacts(contacts, searchText: "ANN")
        XCTAssertEqual(sections.flatMap(\.1).map(\.displayName), ["Anna A", "Hannah H"])
    }

    // MARK: - Helpers

    private func makePerson(_ name: String, nickname: String? = nil, groupIds: [UUID] = [], isPaused: Bool = false) -> Person {
        Person(
            identity: Person.Identity(
                id: UUID(),
                displayName: name,
                nickname: nickname,
                initials: String(name.prefix(2)),
                avatarColor: "#FF6B6B"
            ),
            cadenceId: UUID(),
            groupIds: groupIds,
            isPaused: isPaused,
            isTracked: true,
            touchState: Person.TouchState(lastTouchAt: nil, cadenceAddedAt: Date()),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: Date(), modifiedAt: Date(), sortOrder: 0)
        )
    }

    private func makeContact(_ name: String) -> ContactSummary {
        ContactSummary(identifier: name, displayName: name, initials: String(name.prefix(1)))
    }
}
