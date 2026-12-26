//
//  DataImportServiceIntegrationTests.swift
//  KeepInTouchTests
//
//  Integration tests for the import pipeline using real CoreData repositories.
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class DataImportServiceIntegrationTests: XCTestCase {

    private var context: NSManagedObjectContext!
    private var personRepo: CoreDataPersonRepository!
    private var cadenceRepo: CoreDataCadenceRepository!
    private var groupRepo: CoreDataGroupRepository!
    private var touchRepo: CoreDataTouchEventRepository!
    private var sut: DataImportService!

    override func setUp() async throws {
        try await super.setUp()
        let stack = CoreDataTestStack()
        context = stack.container.newBackgroundContext()
        personRepo = CoreDataPersonRepository(context: context)
        cadenceRepo = CoreDataCadenceRepository(context: context)
        groupRepo = CoreDataGroupRepository(context: context)
        touchRepo = CoreDataTouchEventRepository(context: context)
        sut = DataImportService(
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            touchEventRepository: touchRepo,
            backgroundWorkScheduler: CoreDataBackgroundWorkScheduler(
                contextFactory: { [unowned self] in self.context }
            )
        )
    }

    override func tearDown() async throws {
        sut = nil
        touchRepo = nil
        groupRepo = nil
        cadenceRepo = nil
        personRepo = nil
        context = nil
        try await super.tearDown()
    }

    // MARK: - Helpers

    private func writeExportJSON(_ exportData: ExportData) throws -> URL {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(exportData)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("import-test-\(UUID().uuidString).json")
        try data.write(to: url, options: .atomic)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func writeRawJSON(_ string: String) throws -> URL {
        let data = Data(string.utf8)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("import-test-\(UUID().uuidString).json")
        try data.write(to: url, options: .atomic)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    @discardableResult
    private func seedDefaultCadence(id: UUID = UUID(), name: String = "Weekly") throws -> Cadence {
        let cadence = TestFactory.makeCadence(id: id, name: name, frequencyDays: 7, isDefault: true)
        try cadenceRepo.save(cadence)
        return cadence
    }

    private func makeExportPerson(
        id: UUID = UUID(),
        name: String,
        cadenceId: UUID?,
        groupIds: [UUID] = [],
        lastTouchAt: Date? = nil,
        isPaused: Bool = false,
        touchEvents: [ExportTouchEvent]? = nil
    ) -> ExportPerson {
        let now = Date()
        return ExportPerson(
            id: id,
            displayName: name,
            cadenceId: cadenceId,
            cadenceName: nil,
            groupIds: groupIds,
            groupNames: [],
            lastTouchAt: lastTouchAt,
            isPaused: isPaused,
            createdAt: now,
            modifiedAt: now,
            touchEvents: touchEvents,
            birthday: nil,
            birthdayNotificationsEnabled: nil
        )
    }

    private func makeExportEvent(
        at date: Date,
        method: TouchMethod = .call,
        notes: String? = nil
    ) -> ExportTouchEvent {
        ExportTouchEvent(id: UUID(), at: date, method: method.rawValue, notes: notes)
    }

    // MARK: - Test 1: Happy Path

    func testHappyPath_importsAllEntities() async throws {
        try seedDefaultCadence()

        let cadenceA = UUID()
        let cadenceB = UUID()
        let tagId = UUID()
        let now = Date()

        let events1 = [
            makeExportEvent(at: now.addingTimeInterval(-86400 * 3), method: .call, notes: "Caught up"),
            makeExportEvent(at: now.addingTimeInterval(-86400 * 1), method: .text)
        ]
        let events2 = [
            makeExportEvent(at: now.addingTimeInterval(-86400 * 5), method: .email)
        ]
        let events3 = [
            makeExportEvent(at: now.addingTimeInterval(-86400 * 2), method: .irl),
            makeExportEvent(at: now.addingTimeInterval(-86400 * 7), method: .call)
        ]

        let exportData = ExportData(
            version: 2,
            exportedAt: now,
            cadences: [
                ExportCadence(id: cadenceA, name: "Close Friends", frequencyDays: 3, warningDays: 1, colorHex: "#FF0000", sortOrder: 0, isDefault: false),
                ExportCadence(id: cadenceB, name: "Monthly", frequencyDays: 30, warningDays: 5, colorHex: nil, sortOrder: 1, isDefault: false)
            ],
            groups: [
                ExportGroup(id: tagId, name: "Family", colorHex: "#00FF00", sortOrder: 0)
            ],
            people: [
                makeExportPerson(name: "Alice", cadenceId: cadenceA, groupIds: [tagId], touchEvents: events1),
                makeExportPerson(name: "Bob", cadenceId: cadenceB, touchEvents: events2),
                makeExportPerson(name: "Carol", cadenceId: cadenceA, touchEvents: events3)
            ]
        )

        let url = try writeExportJSON(exportData)
        let preview = await sut.parseImportFile(url: url)
        let previewValue = try XCTUnwrap(preview)

        XCTAssertEqual(previewValue.newPeople.count, 3)
        XCTAssertEqual(previewValue.newCadences.count, 2)
        XCTAssertEqual(previewValue.newGroups.count, 1)
        XCTAssertEqual(previewValue.newTouchEventCount, 5)

        let result = await sut.executeImport(previewValue)

        XCTAssertEqual(result.totalPeople, 3)
        XCTAssertEqual(result.cadencesCreated, 2)
        XCTAssertEqual(result.groupsCreated, 1)

        // Verify persistence via real repos
        let allPeople = personRepo.fetchAll()
        XCTAssertEqual(allPeople.count, 3, "All 3 people should be persisted")

        let allCadences = cadenceRepo.fetchAll()
        XCTAssertEqual(allCadences.count, 3, "Default + 2 imported cadences")
        XCTAssertTrue(allCadences.contains(where: { $0.name == "Close Friends" }))
        XCTAssertTrue(allCadences.contains(where: { $0.name == "Monthly" }))

        let allTags = groupRepo.fetchAll()
        XCTAssertEqual(allTags.count, 1)
        XCTAssertEqual(allTags.first?.name, "Family")

        // Verify touch events total
        var totalEvents = 0
        for person in allPeople {
            totalEvents += touchRepo.fetchAll(for: person.id).count
        }
        XCTAssertEqual(totalEvents, 5, "All 5 touch events should be persisted")
    }

    // MARK: - Test 2: UUID Duplicate

    func testDuplicateUUID_updatesNotDuplicates() async throws {
        let cadenceId = try seedDefaultCadence().id
        let personId = UUID()
        let existingPerson = TestFactory.makePerson(id: personId, name: "Alice", cadenceId: cadenceId)
        try personRepo.save(existingPerson)

        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [],
            groups: [],
            people: [
                makeExportPerson(id: personId, name: "Alice Updated", cadenceId: cadenceId)
            ]
        )

        let url = try writeExportJSON(exportData)
        let previewOpt = await sut.parseImportFile(url: url)
        let preview = try XCTUnwrap(previewOpt)

        XCTAssertEqual(preview.updatedPeople.count, 1, "Should classify as updated")
        XCTAssertTrue(preview.newPeople.isEmpty, "Should not be new")

        _ = await sut.executeImport(preview)

        let allPeople = personRepo.fetchAll()
        XCTAssertEqual(allPeople.count, 1, "Should update, not duplicate")

        let updated = try XCTUnwrap(personRepo.fetch(id: personId))
        XCTAssertEqual(updated.displayName, "Alice Updated")
    }

    // MARK: - Test 3: Name-Only Match

    func testNameOnlyMatch_updatesExistingPerson() async throws {
        let cadenceId = try seedDefaultCadence().id
        let existingId = UUID()
        let existingPerson = TestFactory.makePerson(id: existingId, name: "Sarah Chen", cadenceId: cadenceId)
        try personRepo.save(existingPerson)

        // Different UUID, same name
        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [],
            groups: [],
            people: [
                makeExportPerson(id: UUID(), name: "Sarah Chen", cadenceId: cadenceId)
            ]
        )

        let url = try writeExportJSON(exportData)
        let previewOpt = await sut.parseImportFile(url: url)
        let preview = try XCTUnwrap(previewOpt)

        XCTAssertEqual(preview.updatedPeople.count, 1, "Name-only match should classify as updated")
        XCTAssertTrue(preview.newPeople.isEmpty)
        XCTAssertNotNil(preview.remappedIds.values.first, "Should remap to existing person")

        _ = await sut.executeImport(preview)

        XCTAssertEqual(personRepo.fetchAll().count, 1, "Should not create duplicate")
    }

    // MARK: - Test 4: Touch Event Dedup

    func testTouchEventDedup_skipsExistingEvents() async throws {
        let cadenceId = try seedDefaultCadence().id
        let personId = UUID()
        let person = TestFactory.makePerson(id: personId, name: "Dave", cadenceId: cadenceId)
        try personRepo.save(person)

        let threeDaysAgo = Calendar.current.startOfDay(for: Date()).addingTimeInterval(-86400 * 3 + 3600)
        let fiveDaysAgo = Calendar.current.startOfDay(for: Date()).addingTimeInterval(-86400 * 5 + 3600)
        let oneDayAgo = Calendar.current.startOfDay(for: Date()).addingTimeInterval(-86400 * 1 + 3600)

        // Seed existing events
        try touchRepo.save(TestFactory.makeTouchEvent(personId: personId, at: threeDaysAgo, method: .call, notes: "Hi"))
        try touchRepo.save(TestFactory.makeTouchEvent(personId: personId, at: fiveDaysAgo, method: .text, notes: nil))

        XCTAssertEqual(touchRepo.fetchAll(for: personId).count, 2)

        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [],
            groups: [],
            people: [
                makeExportPerson(
                    id: personId,
                    name: "Dave",
                    cadenceId: cadenceId,
                    touchEvents: [
                        makeExportEvent(at: threeDaysAgo, method: .call, notes: "Hi"),   // duplicate
                        makeExportEvent(at: fiveDaysAgo, method: .text, notes: nil),     // duplicate
                        makeExportEvent(at: oneDayAgo, method: .email, notes: "New")     // genuinely new
                    ]
                )
            ]
        )

        let url = try writeExportJSON(exportData)
        let previewOpt = await sut.parseImportFile(url: url)
        let preview = try XCTUnwrap(previewOpt)

        XCTAssertEqual(preview.newTouchEventCount, 1, "Only the email event should be new")

        _ = await sut.executeImport(preview)

        let allEvents = touchRepo.fetchAll(for: personId)
        XCTAssertEqual(allEvents.count, 3, "2 existing + 1 new = 3 total")
    }

    // MARK: - Test 5: Malformed JSON

    func testMalformedJSON_returnsNilPreview() async throws {
        let url = try writeRawJSON("this is not json at all {{{")

        let preview = await sut.parseImportFile(url: url)

        XCTAssertNil(preview, "Malformed JSON should return nil")
        XCTAssertTrue(personRepo.fetchAll().isEmpty, "No data should be persisted")
        XCTAssertEqual(cadenceRepo.fetchAll().count, 0)
    }

    // MARK: - Test 6: Missing Required Fields

    func testMissingRequiredFields_returnsNilPreview() async throws {
        // Valid JSON but not a valid ExportData or [ExportPerson]
        let url = try writeRawJSON("""
        {"version": 2, "someRandomField": "value"}
        """)

        let preview = await sut.parseImportFile(url: url)

        XCTAssertNil(preview, "Invalid structure should return nil")
    }

    // MARK: - Test 7: Ambiguous Names

    func testAmbiguousNames_createsNewPerson() async throws {
        let cadenceId = try seedDefaultCadence().id

        // Two tracked people with the same name
        try personRepo.save(TestFactory.makePerson(name: "John Smith", cadenceId: cadenceId))
        try personRepo.save(TestFactory.makePerson(name: "John Smith", cadenceId: cadenceId))

        XCTAssertEqual(personRepo.fetchAll().count, 2)

        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [],
            groups: [],
            people: [
                makeExportPerson(name: "John Smith", cadenceId: cadenceId)
            ]
        )

        let url = try writeExportJSON(exportData)
        let previewOpt = await sut.parseImportFile(url: url)
        let preview = try XCTUnwrap(previewOpt)

        // Without CN access, multiple name matches → falls through to new person
        XCTAssertEqual(preview.newPeople.count, 1, "Ambiguous name should create new person")
        XCTAssertTrue(preview.updatedPeople.isEmpty)

        _ = await sut.executeImport(preview)

        XCTAssertEqual(personRepo.fetchAll().count, 3, "2 original + 1 new")
    }

    // MARK: - Test 8: Cadence Merging

    func testCadenceMerging_deduplicatesByName() async throws {
        let defaultCadence = try seedDefaultCadence(name: "Weekly")

        let exportCadenceId = UUID()
        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [
                ExportCadence(id: exportCadenceId, name: "weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, sortOrder: 0, isDefault: false)
            ],
            groups: [],
            people: [
                makeExportPerson(name: "Eve", cadenceId: exportCadenceId)
            ]
        )

        let url = try writeExportJSON(exportData)
        let previewOpt = await sut.parseImportFile(url: url)
        let preview = try XCTUnwrap(previewOpt)

        XCTAssertTrue(preview.newCadences.isEmpty, "Cadence should merge by name (case-insensitive)")
        XCTAssertEqual(preview.cadenceIdMap[exportCadenceId], defaultCadence.id, "Should map to existing cadence")

        _ = await sut.executeImport(preview)

        XCTAssertEqual(cadenceRepo.fetchAll().count, 1, "No duplicate cadence")

        let importedPerson = personRepo.fetchAll().first
        XCTAssertEqual(importedPerson?.cadenceId, defaultCadence.id, "Person should be assigned to existing cadence")
    }

    // MARK: - Test 9: Denormalized Fields

    func testDenormalizedFields_updatedFromImportedEvents() async throws {
        try seedDefaultCadence()

        let fiveDaysAgo = Date().addingTimeInterval(-86400 * 5)
        let oneDayAgo = Date().addingTimeInterval(-86400 * 1)

        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [],
            groups: [],
            people: [
                makeExportPerson(
                    name: "Fiona",
                    cadenceId: nil,
                    touchEvents: [
                        makeExportEvent(at: fiveDaysAgo, method: .call),
                        makeExportEvent(at: oneDayAgo, method: .email, notes: "Latest")
                    ]
                )
            ]
        )

        let url = try writeExportJSON(exportData)
        let previewOpt = await sut.parseImportFile(url: url)
        let preview = try XCTUnwrap(previewOpt)
        _ = await sut.executeImport(preview)

        let person = try XCTUnwrap(personRepo.fetchAll().first)

        // lastTouchAt should reflect the most recent event
        XCTAssertNotNil(person.lastTouchAt)
        if let lastTouch = person.lastTouchAt {
            let daysBetween = Calendar.current.dateComponents([.day], from: lastTouch, to: oneDayAgo).day ?? 99
            XCTAssertEqual(daysBetween, 0, "lastTouchAt should match the most recent imported event")
        }
        XCTAssertEqual(person.lastTouchMethod, .email, "lastTouchMethod should match most recent event")
        XCTAssertEqual(person.lastTouchNotes, "Latest")
    }

    // MARK: - Test 10: Empty Display Name

    func testEmptyDisplayName_skipped() async throws {
        try seedDefaultCadence()

        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [],
            groups: [],
            people: [
                makeExportPerson(name: "   ", cadenceId: nil),   // whitespace-only
                makeExportPerson(name: "Valid Person", cadenceId: nil)
            ]
        )

        let url = try writeExportJSON(exportData)
        let previewOpt = await sut.parseImportFile(url: url)
        let preview = try XCTUnwrap(previewOpt)

        XCTAssertEqual(preview.skippedCount, 1, "Whitespace name should be skipped")
        XCTAssertEqual(preview.newPeople.count, 1, "Only valid person should be included")
        XCTAssertEqual(preview.newPeople.first?.displayName, "Valid Person")
    }

    // MARK: - People who share a name

    /// Two people called John Smith, told apart by frequency and history, and
    /// a backup of them.
    private func backUpTwoJohns(addedTogether: Bool = false) throws -> (daily: Person, monthly: Person, file: URL) {
        let daily = TestFactory.makeCadence(name: "Daily", frequencyDays: 1)
        let monthly = TestFactory.makeCadence(name: "Monthly", frequencyDays: 30)
        try cadenceRepo.batchSave([daily, monthly])
        var johns = [daily, monthly].map { TestFactory.makePerson(name: "John Smith", cadenceId: $0.id) }
        johns[0].createdAt = Date(timeIntervalSince1970: 1_700_000_000)
        johns[1].createdAt = addedTogether ? johns[0].createdAt : Date(timeIntervalSince1970: 1_710_000_000)
        johns[1].sortOrder = 1
        try personRepo.batchSave(johns)
        let dayAgo = Date().addingTimeInterval(-86_400)
        try touchRepo.batchSave([
            TestFactory.makeTouchEvent(personId: johns[0].id, at: dayAgo, method: .text, notes: "Daily John"),
            TestFactory.makeTouchEvent(personId: johns[1].id, at: dayAgo, method: .call, notes: "Monthly John")
        ])
        let exporter = DataExportService(
            personRepository: personRepo, cadenceRepository: cadenceRepo,
            groupRepository: groupRepo, touchEventRepository: touchRepo
        )
        let file = try XCTUnwrap(exporter.exportJSON().first)
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        return (johns[0], johns[1], file)
    }

    private func importBackup(_ url: URL) async throws {
        let preview = await sut.parseImportFile(url: url)
        _ = await sut.executeImport(try XCTUnwrap(preview))
    }

    /// Both Johns are there, each with his own frequency and only his history.
    private func assertTwoJohns(_ moment: String, file: StaticString = #filePath, line: UInt = #line) {
        let names = Dictionary(uniqueKeysWithValues: cadenceRepo.fetchAll().map { ($0.id, $0.name) })
        let found = personRepo.fetchAll().map { person in
            let notes = touchRepo.fetchAll(for: person.id).compactMap(\.notes).sorted().joined(separator: " + ")
            return "\(names[person.cadenceId] ?? "?"): \(notes)"
        }
        XCTAssertEqual(found.sorted(), ["Daily: Daily John", "Monthly: Monthly John"], moment, file: file, line: line)
    }

    func testSameName_removedOneComesBack_andTheOtherIsUntouched() async throws {
        let backup = try backUpTwoJohns()
        try personRepo.delete(id: backup.monthly.id)

        try await importBackup(backup.file)
        assertTwoJohns("After the import")
        try await importBackup(backup.file)
        assertTwoJohns("After importing the same file again")
    }

    /// The same with the other one removed: the order in the file must not matter.
    func testSameName_otherOneRemoved_comesBackToo() async throws {
        let backup = try backUpTwoJohns()
        try personRepo.delete(id: backup.daily.id)

        try await importBackup(backup.file)
        assertTwoJohns("After the import")
        try await importBackup(backup.file)
        assertTwoJohns("After importing the same file again")
    }

    func testSameName_bothRemoved_importedTwice_staysTwo() async throws {
        let backup = try backUpTwoJohns()
        try personRepo.delete(id: backup.daily.id)
        try personRepo.delete(id: backup.monthly.id)

        try await importBackup(backup.file)
        assertTwoJohns("After the import")
        try await importBackup(backup.file)
        assertTwoJohns("After importing the same file again")
    }

    /// Onboarding adds everyone at one moment, so on a restored phone only
    /// their history tells the Johns apart.
    func testSameName_addedTogether_restored_thenOneRemoved_comesBack() async throws {
        let backup = try backUpTwoJohns(addedTogether: true)
        try personRepo.delete(id: backup.daily.id)
        try personRepo.delete(id: backup.monthly.id)
        try await importBackup(backup.file)
        let restoredDaily = try XCTUnwrap(personRepo.fetchAll().first {
            touchRepo.fetchAll(for: $0.id).contains { $0.notes == "Daily John" }
        })
        try personRepo.delete(id: restoredDaily.id)

        try await importBackup(backup.file)
        assertTwoJohns("After importing the same file again")
    }

    /// Monthly John has nothing in the history but, at most, the connection
    /// onboarding logged for both. He must not be taken for Daily John, who
    /// comes first in the file.
    private func assertRemainingJohnKeepsHisRecord(sharedConnection: Bool, line: UInt = #line) async throws {
        let cadences = [
            TestFactory.makeCadence(name: "Daily", frequencyDays: 1),
            TestFactory.makeCadence(name: "Monthly", frequencyDays: 30)
        ]
        try cadenceRepo.batchSave(cadences)
        var johns = cadences.map { TestFactory.makePerson(name: "John Smith", cadenceId: $0.id) }
        for index in johns.indices {
            johns[index].createdAt = Date(timeIntervalSince1970: 1_700_000_000)
            johns[index].sortOrder = index
        }
        try personRepo.batchSave(johns)
        let dayAgo = Date().addingTimeInterval(-86_400)
        var events = [TestFactory.makeTouchEvent(personId: johns[0].id, at: dayAgo, method: .text, notes: "Daily John")]
        if sharedConnection {
            events += johns.map { TestFactory.makeTouchEvent(personId: $0.id, at: dayAgo, method: .other, notes: nil) }
        }
        try touchRepo.batchSave(events)
        let exporter = DataExportService(
            personRepository: personRepo, cadenceRepository: cadenceRepo,
            groupRepository: groupRepo, touchEventRepository: touchRepo
        )
        let file = try XCTUnwrap(exporter.exportJSON().first)
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }

        for john in johns { try personRepo.delete(id: john.id) }
        try await importBackup(file)
        let daily = try XCTUnwrap(personRepo.fetchAll().first { $0.cadenceId == cadences[0].id })
        let monthly = try XCTUnwrap(personRepo.fetchAll().first { $0.cadenceId == cadences[1].id })
        try personRepo.delete(id: daily.id)
        try await importBackup(file)

        XCTAssertEqual(personRepo.fetchAll().count, 2, line: line)
        XCTAssertEqual(personRepo.fetch(id: monthly.id)?.cadenceId, cadences[1].id, line: line)
        XCTAssertEqual(touchRepo.fetchAll(for: monthly.id).compactMap(\.notes), [], line: line)
    }

    func testSameName_addedTogether_remainingOneHasNoHistory_isUntouched() async throws {
        try await assertRemainingJohnKeepsHisRecord(sharedConnection: false)
    }

    func testSameName_addedTogether_withTheSameFirstConnection_isUntouched() async throws {
        try await assertRemainingJohnKeepsHisRecord(sharedConnection: true)
    }

    func testContactCard_isNotSharedByTwoPeople() {
        let ids = (0..<5).map { _ in UUID() }
        let results = DataImportService.withoutSharedCards([
            .matched(personId: ids[0], displayName: "John Smith", cnIdentifier: "namesake"),
            .matched(personId: ids[1], displayName: "Ann Lee", cnIdentifier: "twice"),
            .matched(personId: ids[2], displayName: "Ann Lee", cnIdentifier: "twice"),
            .matched(personId: ids[3], displayName: "Bob", cnIdentifier: "free"),
            .matched(personId: ids[4], displayName: "Eve", cnIdentifier: "perhaps the other Eve's")
        ], linked: ["namesake"], unlinkedNames: ["eve"])

        let matched = results.compactMap { result -> UUID? in
            if case .matched(let personId, _, _) = result { return personId }
            return nil
        }
        XCTAssertEqual(results.count, 5, "Nobody is dropped")
        XCTAssertEqual(matched, [ids[3]])
    }

    /// Restores two Johns who were added together, changes something, removes
    /// one and imports again. The other must keep his groups and frequency.
    private func assertTheOtherJohnIsUntouched(
        removing removed: Int, frequencies: [Int], groups: [UUID] = [], method: String = "Text",
        change: (Person) throws -> Void = { _ in }, line: UInt = #line
    ) async throws {
        let cadences = [7, 30].map { TestFactory.makeCadence(name: "Every \($0)", frequencyDays: $0) }
        try cadenceRepo.batchSave(cadences)
        let file = try writeExportJSON(ExportData(
            version: 3, exportedAt: Date(), cadences: cadences.map(ExportCadence.from), groups: [],
            people: (0...1).map { index in
                let made = Date(timeIntervalSince1970: 1_700_000_000)
                let event = ExportTouchEvent(id: UUID(), at: Date().addingTimeInterval(-86_400), method: method, notes: nil)
                return ExportPerson(
                    id: UUID(), displayName: "John Smith", cadenceId: cadences[frequencies[index]].id, cadenceName: nil,
                    groupIds: groups.isEmpty ? [] : [groups[index]], groupNames: [], lastTouchAt: nil, isPaused: false,
                    createdAt: made, modifiedAt: made, touchEvents: groups.isEmpty && index == 0 ? [event] : nil,
                    birthday: nil, birthdayNotificationsEnabled: nil
                )
            }
        ))
        try await importBackup(file)
        let johns = personRepo.fetchAll()
        XCTAssertEqual(johns.count, 2, line: line)
        let kept = johns[1 - removed]
        try change(kept)
        try personRepo.delete(id: johns[removed].id)

        try await importBackup(file)

        XCTAssertEqual(personRepo.fetchAll().count, 2, line: line)
        XCTAssertEqual(personRepo.fetch(id: kept.id)?.cadenceId, kept.cadenceId, line: line)
        XCTAssertEqual(personRepo.fetch(id: kept.id)?.groupIds, kept.groupIds, line: line)
    }

    func testSameName_connectionEditedSince_isKnownByHisFrequency() async throws {
        try await assertTheOtherJohnIsUntouched(removing: 1, frequencies: [0, 1], change: { john in
            var event = try XCTUnwrap(self.touchRepo.fetchAll(for: john.id).first)
            event.notes = "Added later"
            try self.touchRepo.save(event)
        })
    }

    func testSameName_connectionOfAKindThisVersionDoesNotKnow_counts() async throws {
        try await assertTheOtherJohnIsUntouched(removing: 1, frequencies: [0, 0], method: "WhatsApp")
    }

    func testSameName_nothingLogged_sameFrequency_isKnownByHisGroup() async throws {
        let groups = ["Work", "Family"].map { TestFactory.makeGroup(name: $0) }
        try groupRepo.batchSave(groups)
        try await assertTheOtherJohnIsUntouched(removing: 0, frequencies: [0, 0], groups: groups.map(\.id))
    }

    /// One John added by hand, two in the file: the first is taken for him and
    /// the second is new. The same file again adds nobody.
    func testSameName_oneAddedByHand_importedTwice_staysTwo() async throws {
        let backup = try backUpTwoJohns()
        try personRepo.delete(id: backup.daily.id)
        try personRepo.delete(id: backup.monthly.id)
        try personRepo.save(TestFactory.makePerson(name: "John Smith", cadenceId: backup.daily.cadenceId))

        try await importBackup(backup.file)
        assertTwoJohns("After the import")
        try await importBackup(backup.file)
        assertTwoJohns("After importing the same file again")
    }

    /// A John added since the backup is someone else: the removed one's history
    /// must not land on him.
    func testSameName_newJohnAddedSince_isUntouched() async throws {
        let backup = try backUpTwoJohns()
        try personRepo.delete(id: backup.monthly.id)
        let newer = TestFactory.makePerson(name: "John Smith", cadenceId: backup.daily.cadenceId)
        try personRepo.save(newer)

        try await importBackup(backup.file)

        XCTAssertEqual(personRepo.fetchAll().count, 3)
        XCTAssertTrue(touchRepo.fetchAll(for: newer.id).isEmpty)
    }
}
