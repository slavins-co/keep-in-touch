//
//  ImportStarterSettingsTests.swift
//  KeepInTouchTests
//
//  #547: a new install already has Weekly, Bi-Weekly, Monthly, Quarterly and
//  four groups, so a backup's own versions of those match by name. The backup
//  wins only where nobody has edited the app's version.
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class ImportStarterSettingsTests: XCTestCase {

    private var eraser: StoreEraser!
    private var people: CoreDataPersonRepository!
    private var cadences: CoreDataCadenceRepository!
    private var groups: CoreDataGroupRepository!
    private var touches: CoreDataTouchEventRepository!
    private var exporter: DataExportService!
    private var importer: DataImportService!

    override func setUp() async throws {
        try await super.setUp()
        let context = CoreDataTestStack().container.newBackgroundContext()
        eraser = StoreEraser(context: context)
        people = CoreDataPersonRepository(context: context)
        cadences = CoreDataCadenceRepository(context: context)
        groups = CoreDataGroupRepository(context: context)
        touches = CoreDataTouchEventRepository(context: context)
        exporter = DataExportService(
            personRepository: people, cadenceRepository: cadences,
            groupRepository: groups, touchEventRepository: touches
        )
        importer = DataImportService(
            personRepository: people, cadenceRepository: cadences,
            groupRepository: groups, touchEventRepository: touches,
            backgroundWorkScheduler: CoreDataBackgroundWorkScheduler(contextFactory: { context })
        )
        try DefaultDataSeeder(context: context).seedIfNeeded()
    }

    // MARK: - Helpers

    private func cadence(_ name: String) throws -> Cadence {
        try XCTUnwrap(cadences.fetchAll().first { $0.name == name })
    }

    private func group(_ name: String) throws -> StayInTouch.Group {
        try XCTUnwrap(groups.fetchAll().first { $0.name == name })
    }

    /// The edits go through the screens' own view models, so the tests hold
    /// only while those still mark what someone edited.
    private func edit(_ name: String, days: Int, warning: Int, makeDefault: Bool = false) throws {
        var edited = try cadence(name)
        edited.frequencyDays = days
        edited.warningDays = warning
        ManageCadencesViewModel(cadenceRepository: cadences, personRepository: people)
            .save(edited, makeDefault: makeDefault)
    }

    private func recolor(_ name: String, _ colorHex: String) throws {
        var edited = try group(name)
        edited.colorHex = colorHex
        ManageGroupsViewModel(groupRepository: groups, personRepository: people).save(edited)
    }

    private func exportThenErase() throws -> URL {
        // Export names carry the time to the second, so two in one test would collide.
        let exported = try XCTUnwrap(exporter.exportJSON().first)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("export-\(UUID().uuidString).json")
        try FileManager.default.moveItem(at: exported, to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        try eraser.eraseAll()
        return url
    }

    @discardableResult
    private func importFile(_ url: URL) async throws -> ImportPreview {
        let parsed = await importer.parseImportFile(url: url)
        let preview = try XCTUnwrap(parsed)
        _ = await importer.executeImport(preview)
        return preview
    }

    /// Into a store where one kind of save fails, as with no free storage.
    private func importFile(
        _ url: URL, people: PersonRepository, cadences: CadenceRepository, touches: TouchEventRepository
    ) async throws -> ImportResult {
        let sut = DataImportService(
            personRepository: people, cadenceRepository: cadences,
            groupRepository: groups, touchEventRepository: touches,
            backgroundWorkScheduler: FixedScopeScheduler(scope: BackgroundRepositoryScope(
                personRepository: people, cadenceRepository: cadences,
                groupRepository: groups, touchEventRepository: touches
            ))
        )
        let parsed = await sut.parseImportFile(url: url)
        return await sut.executeImport(try XCTUnwrap(parsed))
    }

    private func exportOnePersonThenErase() throws -> URL {
        let person = TestFactory.makePerson(name: "Sample Person", cadenceId: try cadence("Monthly").id)
        try people.save(person)
        try touches.save(TestFactory.makeTouchEvent(personId: person.id, at: Date(timeIntervalSinceNow: -86_400)))
        return try exportThenErase()
    }

    private func importCadences(_ cadences: [[String: Any]]) async throws {
        let file: [String: Any] = [
            "version": 3, "exportedAt": "2026-03-01T12:00:00Z", "groups": [Any](), "people": [Any](),
            "cadences": cadences
        ]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("starters-\(UUID().uuidString).json")
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        try await importFile(url)
    }

    // MARK: - After an erase

    func testEditedStarters_comeBack() async throws {
        try edit("Monthly", days: 45, warning: 9)
        try recolor("Work", "#112233")
        try people.save(TestFactory.makePerson(name: "Sample Person", cadenceId: try cadence("Monthly").id))

        try await importFile(try exportThenErase())

        let monthly = try cadence("Monthly")
        XCTAssertEqual(monthly.frequencyDays, 45)
        XCTAssertEqual(monthly.warningDays, 9)
        XCTAssertEqual(try group("Work").colorHex, "#112233")
        XCTAssertEqual(people.fetchAll().first?.cadenceId, monthly.id)
        XCTAssertEqual(cadences.fetchAll().count, 4, "Updated in place, not added again")
        XCTAssertEqual(groups.fetchAll().count, 4)
    }

    func testChosenDefault_comesBack() async throws {
        try edit("Monthly", days: 30, warning: 5, makeDefault: true)

        let preview = try await importFile(try exportThenErase())

        XCTAssertEqual(preview.updatedCadences.map(\.name), ["Monthly"], "The preview announces it")
        XCTAssertEqual(Cadence.effectiveDefault(in: cadences.fetchAll())?.name, "Monthly")
        XCTAssertEqual(cadences.fetchAll().filter(\.isDefault).map(\.name), ["Monthly"])
    }

    func testChosenDefault_ofTheirOwn_comesBack() async throws {
        let own = TestFactory.makeCadence(name: "Every ten days", frequencyDays: 10, isDefault: false)
        ManageCadencesViewModel(cadenceRepository: cadences, personRepository: people).save(own, makeDefault: true)

        try await importFile(try exportThenErase())

        XCTAssertEqual(cadences.fetchAll().filter(\.isDefault).map(\.name), ["Every ten days"])
    }

    // MARK: - Into an app with its own edits

    func testEditsMadeInTheApp_stay() async throws {
        try edit("Monthly", days: 45, warning: 9, makeDefault: true)
        try recolor("Work", "#112233")
        let url = try exportThenErase()
        try edit("Monthly", days: 60, warning: 7)
        try edit("Weekly", days: 7, warning: 2, makeDefault: true)
        try recolor("Work", "#445566")

        try await importFile(url)

        XCTAssertEqual(try cadence("Monthly").frequencyDays, 60)
        XCTAssertEqual(try cadence("Monthly").warningDays, 7)
        XCTAssertEqual(try group("Work").colorHex, "#445566")
        XCTAssertEqual(cadences.fetchAll().filter(\.isDefault).map(\.name), ["Weekly"])
    }

    /// Saving the default clears the flag on the others, which isn't an edit of them.
    func testEditingTheDefaultHere_leavesTheOthersOpenToTheFile() async throws {
        try edit("Monthly", days: 45, warning: 9)
        let url = try exportThenErase()
        try edit("Weekly", days: 6, warning: 2, makeDefault: true)

        try await importFile(url)

        XCTAssertEqual(try cadence("Monthly").frequencyDays, 45)
        XCTAssertEqual(try cadence("Weekly").frequencyDays, 6)
    }

    func testGroupMadeFromAPerson_keepsItsColor() async throws {
        let now = Date()
        let climbing = StayInTouch.Group(
            id: UUID(), name: "Climbing", colorHex: "#112233", sortOrder: 4, createdAt: now, modifiedAt: now
        )
        ManageGroupsViewModel(groupRepository: groups, personRepository: people).save(climbing)
        let url = try exportThenErase()
        let person = TestFactory.makePerson(name: "Sample Person", cadenceId: try cadence("Monthly").id)
        try people.save(person)
        let detail = PersonDetailViewModel(
            person: person, personRepository: people, cadenceRepository: cadences,
            groupRepository: groups, touchRepository: touches
        )
        XCTAssertTrue(detail.createGroup(StayInTouch.Group(
            id: UUID(), name: "Climbing", colorHex: "#445566", sortOrder: 4, createdAt: now, modifiedAt: now
        )))

        try await importFile(url)

        XCTAssertEqual(try group("Climbing").colorHex, "#445566")
    }

    // MARK: - A second import

    /// A default that came from a file wasn't chosen in this app.
    func testDefaultFromAFile_givesWayToALaterFile() async throws {
        try edit("Monthly", days: 30, warning: 5, makeDefault: true)
        let first = try exportThenErase()
        try edit("Quarterly", days: 90, warning: 10, makeDefault: true)
        let second = try exportThenErase()

        try await importFile(first)
        let again = try await importFile(first)
        XCTAssertTrue(again.isEmpty, "The same file twice has nothing left to change")
        try await importFile(second)

        XCTAssertEqual(cadences.fetchAll().filter(\.isDefault).map(\.name), ["Quarterly"])
    }

    func testNothingEdited_changesNothing() async throws {
        let before = cadences.fetchAll().map { "\($0.name) \($0.frequencyDays) \($0.warningDays) \($0.isDefault)" }

        try await importFile(try exportThenErase())

        let after = cadences.fetchAll().map { "\($0.name) \($0.frequencyDays) \($0.warningDays) \($0.isDefault)" }
        XCTAssertEqual(after, before)
    }

    /// The app allows 1 to 365 days, with a warning shorter than that (I8).
    func testValuesTheAppDoesNotAllow_areIgnored() async throws {
        try await importCadences([
            ["id": UUID().uuidString, "name": "Weekly", "frequencyDays": 0, "warningDays": 0,
             "sortOrder": 0, "isDefault": true],
            ["id": UUID().uuidString, "name": "Monthly", "frequencyDays": 20, "warningDays": 20,
             "sortOrder": 1, "isDefault": true]
        ])

        XCTAssertEqual(try cadence("Weekly").frequencyDays, 7)
        XCTAssertEqual(try cadence("Monthly").frequencyDays, 30)
    }

    func testNameTheFileRepeats_takesItsFirstEntry() async throws {
        try await importCadences([
            ["id": UUID().uuidString, "name": "Weekly", "frequencyDays": 7, "warningDays": 2,
             "sortOrder": 0, "isDefault": true],
            ["id": UUID().uuidString, "name": "Monthly", "frequencyDays": 30, "warningDays": 5,
             "sortOrder": 1, "isDefault": false],
            ["id": UUID().uuidString, "name": "monthly ", "frequencyDays": 45, "warningDays": 9,
             "sortOrder": 2, "isDefault": false]
        ])

        XCTAssertEqual(try cadence("Monthly").frequencyDays, 30)
    }

    /// The result drives the toast and the success haptic (P39).
    func testFailedFrequencySave_isNotReported_andGroupsStillSave() async throws {
        try edit("Monthly", days: 45, warning: 9)
        try recolor("Work", "#112233")
        let url = try exportThenErase()
        let failing = MockCadenceRepository()
        failing.cadences = cadences.fetchAll()
        failing.batchSaveError = CocoaError(.fileWriteOutOfSpace)

        let result = try await importFile(url, people: people, cadences: failing, touches: touches)

        XCTAssertTrue(result.saveFailed)
        XCTAssertEqual(result.cadencesCreated, 0)
        XCTAssertEqual(result.groupsCreated, 1)
        XCTAssertEqual(try group("Work").colorHex, "#112233")
    }

    /// The import said "Import complete" with nobody saved (#575).
    func testFailedPeopleSave_reportsNobody_andSavesNoHistory() async throws {
        let url = try exportOnePersonThenErase()
        let failing = MockPersonRepository()
        failing.batchSaveError = CocoaError(.fileWriteOutOfSpace)

        let result = try await importFile(url, people: failing, cadences: cadences, touches: touches)

        XCTAssertTrue(result.saveFailed)
        XCTAssertTrue(result.importedPeople.isEmpty)
        XCTAssertEqual(result.totalPeople, 0)
        XCTAssertTrue(touches.fetchAll(since: nil).isEmpty)
    }

    func testFailedHistorySave_isReported_andLeavesLastTouchAlone() async throws {
        let url = try exportOnePersonThenErase()
        let failing = MockTouchEventRepository()
        failing.saveError = CocoaError(.fileWriteOutOfSpace)

        let result = try await importFile(url, people: people, cadences: cadences, touches: failing)

        XCTAssertTrue(result.saveFailed)
        XCTAssertEqual(result.importedPeople.map(\.displayName), ["Sample Person"])
        XCTAssertEqual(people.fetchAll().count, 1)
        XCTAssertNil(people.fetchAll().first?.lastTouchAt, "Nothing in the history backs it")
    }

    func testDefaultWithValuesTheAppDoesNotAllow_isNotChosen() async throws {
        try await importCadences([
            ["id": UUID().uuidString, "name": "Broken", "frequencyDays": 0, "warningDays": 0,
             "sortOrder": 0, "isDefault": true]
        ])

        XCTAssertEqual(Cadence.effectiveDefault(in: cadences.fetchAll())?.name, "Weekly")
    }
}

private struct FixedScopeScheduler: BackgroundWorkScheduler {
    let scope: BackgroundRepositoryScope

    func perform<T: Sendable>(_ work: @escaping @Sendable (BackgroundRepositoryScope) -> T) async -> T {
        work(scope)
    }
}
