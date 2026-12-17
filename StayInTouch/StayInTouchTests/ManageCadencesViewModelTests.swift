//
//  ManageCadencesViewModelTests.swift
//  KeepInTouchTests
//
//  Created by Claude on 2/27/26.
//

import XCTest
@testable import StayInTouch

@MainActor
final class ManageCadencesViewModelTests: XCTestCase {
    private var cadenceRepo: MockCadenceRepository!
    private var personRepo: MockPersonRepository!
    private var sut: ManageCadencesViewModel!

    private var defaultCadence: Cadence!
    private var customGroup: Cadence!

    override func setUp() async throws {
        try await super.setUp()
        cadenceRepo = MockCadenceRepository()
        personRepo = MockPersonRepository()

        defaultCadence = TestFactory.makeCadence(id: UUID(), name: "Weekly", isDefault: true)
        customGroup = TestFactory.makeCadence(id: UUID(), name: "Monthly", frequencyDays: 30, isDefault: false)

        cadenceRepo.cadences = [defaultCadence, customGroup]

        sut = ManageCadencesViewModel(
            cadenceRepository: cadenceRepo,
            personRepository: personRepo
        )
    }

    // MARK: - Cascade Delete: Cadence → People Reassignment

    func testDeleteGroupReassignsPeopleToDefaultGroup() {
        let person1 = TestFactory.makePerson(name: "Alice", cadenceId: customGroup.id)
        let person2 = TestFactory.makePerson(name: "Bob", cadenceId: customGroup.id)
        personRepo.people = [person1, person2]

        sut.delete(cadence: customGroup)

        let savedPeople = personRepo.savedPersons
        let reassigned = savedPeople.filter { $0.cadenceId == defaultCadence.id }
        XCTAssertEqual(reassigned.count, 2, "Both people should be reassigned to the default group")
    }

    func testDeleteGroupCallsRepositoryDelete() {
        sut.delete(cadence: customGroup)

        XCTAssertFalse(cadenceRepo.cadences.contains(where: { $0.id == customGroup.id }),
                       "Cadence should be removed from repository")
    }

    func testDeleteGroupUsesBatchSave() {
        let person1 = TestFactory.makePerson(name: "Alice", cadenceId: customGroup.id)
        let person2 = TestFactory.makePerson(name: "Bob", cadenceId: customGroup.id)
        personRepo.people = [person1, person2]

        sut.delete(cadence: customGroup)

        XCTAssertEqual(personRepo.batchSaveCallCount, 1,
                       "Should use single batchSave instead of individual saves")
        let reassigned = personRepo.savedPersons.filter { $0.cadenceId == defaultCadence.id }
        XCTAssertEqual(reassigned.count, 2,
                       "Both people should be reassigned via batch save")
    }

    func testDeleteGroupWithNoPeopleJustDeletes() {
        personRepo.people = []

        sut.delete(cadence: customGroup)

        XCTAssertTrue(personRepo.savedPersons.isEmpty, "No people should be saved when none exist in the group")
        XCTAssertFalse(cadenceRepo.cadences.contains(where: { $0.id == customGroup.id }),
                       "Cadence should still be deleted")
    }

    // MARK: - Default badge and plurals (#442, B4, B5)

    func testDefaultBadge_onlyOnTheFirstDefaultInSortOrder() {
        // The seeder marks every starter frequency isDefault; only the one the
        // app actually uses (first isDefault by sortOrder) is "Default".
        let names = ["Weekly", "Biweekly", "Monthly", "Quarterly"]
        let seeded: [Cadence] = names.enumerated().map { index, name in
            var cadence = TestFactory.makeCadence(name: name, isDefault: true)
            cadence.sortOrder = index
            return cadence
        }
        cadenceRepo.cadences = seeded.reversed()
        sut.load()

        let badged = sut.cadences.filter { sut.showsDefaultBadge(for: $0) }
        XCTAssertEqual(badged.map(\.name), ["Weekly"])
    }

    func testDefaultBadge_matchesTheCadenceDeleteFallsBackTo() {
        sut.load()
        XCTAssertTrue(sut.showsDefaultBadge(for: defaultCadence))
        XCTAssertFalse(sut.showsDefaultBadge(for: customGroup))
    }

    func testSummary_inflectsDaysAndContacts() {
        personRepo.people = [TestFactory.makePerson(name: "Ann", cadenceId: customGroup.id)]
        var daily = TestFactory.makeCadence(name: "Daily", frequencyDays: 1, isDefault: false)
        daily.sortOrder = 5
        cadenceRepo.cadences.append(daily)
        sut.load()

        XCTAssertEqual(sut.summary(for: customGroup), "Every 30 days, 1 person")
        XCTAssertEqual(sut.summary(for: daily), "Every 1 day, 0 people")
    }

    // MARK: - Delete guard follows the effective default (#442 follow-up)

    private func seedFourDefaults() -> [Cadence] {
        let seeded: [Cadence] = ["Weekly", "Biweekly", "Monthly", "Quarterly"].enumerated().map { index, name in
            var cadence = TestFactory.makeCadence(name: name, isDefault: true)
            cadence.sortOrder = index
            return cadence
        }
        cadenceRepo.cadences = seeded
        sut.load()
        return seeded
    }

    func testCanDelete_blocksOnlyTheEffectiveDefault() {
        let seeded = seedFourDefaults()
        XCTAssertFalse(sut.canDelete(seeded[0]), "The badged default can't be deleted (I9)")
        XCTAssertTrue(sut.canDelete(seeded[1]), "An unbadged seeded frequency can be deleted")
        XCTAssertTrue(sut.canDelete(seeded[3]))
    }

    func testDelete_unbadgedSeededDefault_deletesAndMovesPeopleToEffectiveDefault() {
        let seeded = seedFourDefaults()
        personRepo.people = [TestFactory.makePerson(name: "Ann", cadenceId: seeded[1].id)]

        sut.delete(cadence: seeded[1])

        XCTAssertFalse(cadenceRepo.cadences.contains { $0.id == seeded[1].id })
        XCTAssertEqual(personRepo.people.first?.cadenceId, seeded[0].id, "People move to the badged default")
    }

    func testDelete_effectiveDefault_isRefused() {
        let seeded = seedFourDefaults()

        sut.delete(cadence: seeded[0])

        XCTAssertTrue(cadenceRepo.cadences.contains { $0.id == seeded[0].id }, "The badged default survives")
    }

    // MARK: - No flagged default (#468, from #477's review)

    func testNoFlaggedDefault_firstInOrderIsTheDefault_andCannotBeDeleted() {
        let unflagged: [Cadence] = ["Weekly", "Monthly"].enumerated().map { index, name in
            var cadence = TestFactory.makeCadence(name: name, isDefault: false)
            cadence.sortOrder = index
            return cadence
        }
        cadenceRepo.cadences = unflagged.reversed()
        sut.load()

        XCTAssertEqual(sut.defaultCadence()?.id, unflagged[0].id)
        XCTAssertTrue(sut.showsDefaultBadge(for: unflagged[0]))
        XCTAssertFalse(sut.canDelete(unflagged[0]))

        sut.delete(cadence: unflagged[1])
        sut.delete(cadence: unflagged[0])

        XCTAssertEqual(cadenceRepo.cadences.map(\.id), [unflagged[0].id], "The last frequency can't be deleted")
    }

    func testEffectiveDefault_ordersFlaggedFirstThenSortOrder() {
        var a = TestFactory.makeCadence(name: "A", isDefault: false); a.sortOrder = 0
        var b = TestFactory.makeCadence(name: "B", isDefault: true); b.sortOrder = 2
        var c = TestFactory.makeCadence(name: "C", isDefault: true); c.sortOrder = 1
        XCTAssertEqual(Cadence.effectiveDefault(in: [a, b, c])?.name, "C")
        XCTAssertEqual(Cadence.effectiveDefault(in: [a])?.name, "A")
        XCTAssertNil(Cadence.effectiveDefault(in: []))
    }
}
