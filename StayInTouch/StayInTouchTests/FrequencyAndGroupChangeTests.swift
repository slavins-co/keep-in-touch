//
//  FrequencyAndGroupChangeTests.swift
//  KeepInTouchTests
//
//  #579: Home and the reminders reload on `.personDidChange`, so an edited or
//  deleted frequency or group has to post it.
//

import XCTest
@testable import StayInTouch

@MainActor
final class FrequencyAndGroupChangeTests: XCTestCase {
    private let people = MockPersonRepository()
    private let cadences = MockCadenceRepository()
    private let groups = MockGroupRepository()
    private var weekly: Cadence!
    private var yearly: Cadence!

    override func setUp() async throws {
        try await super.setUp()
        weekly = TestFactory.makeCadence()
        yearly = TestFactory.makeCadence(name: "Yearly", frequencyDays: 365, isDefault: false)
        cadences.cadences = [weekly, yearly]
    }

    private var manageCadences: ManageCadencesViewModel {
        ManageCadencesViewModel(cadenceRepository: cadences, personRepository: people)
    }
    private var manageGroups: ManageGroupsViewModel {
        ManageGroupsViewModel(groupRepository: groups, personRepository: people)
    }

    private func assertPosts(_ change: () -> Void, line: UInt = #line) {
        let counter = expectation(forNotification: .personDidChange, object: nil)
        change()
        XCTAssertEqual(XCTWaiter().wait(for: [counter], timeout: 0.5), .completed, line: line)
    }

    func testEveryChange_reachesHomeAndTheReminders() {
        let group = TestFactory.makeGroup()
        assertPosts { manageCadences.save(yearly, makeDefault: false) }
        assertPosts { manageCadences.delete(cadence: yearly) }
        assertPosts { manageGroups.save(group) }
        assertPosts { manageGroups.delete(group: group) }
    }

    func testAFrequencyStays_whenItsPeopleCouldNotBeMoved() {
        people.people = [TestFactory.makePerson(cadenceId: yearly.id)]
        people.batchSaveError = CocoaError(.fileWriteOutOfSpace)
        manageCadences.delete(cadence: yearly)
        XCTAssertNotNil(cadences.fetch(id: yearly.id))
    }

    func testHome_dropsAFilterWhoseGroupOrFrequencyIsGone() throws {
        let group = TestFactory.makeGroup()
        groups.groups = [group]
        people.people = [TestFactory.makePerson(cadenceId: yearly.id, groupIds: [group.id])]
        let home = HomeViewModel(
            personRepository: people, cadenceRepository: cadences, groupRepository: groups,
            settingsRepository: MockSettingsRepository(),
            promptStore: FreshStartPromptStore(defaults: try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString)))
        )
        home.selectedGroupId = group.id
        home.selectedCadenceId = yearly.id
        home.load()
        XCTAssertEqual(home.selectedGroupId, group.id)

        manageGroups.delete(group: group)
        manageCadences.delete(cadence: yearly)
        home.load()

        XCTAssertNil(home.selectedGroupId)
        XCTAssertNil(home.selectedCadenceId)
    }
}
