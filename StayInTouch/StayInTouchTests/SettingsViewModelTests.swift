//
//  SettingsViewModelTests.swift
//  KeepInTouchTests
//
//  Created by Codex on 2/24/26.
//

import Combine
import XCTest
@testable import StayInTouch

@MainActor
final class SettingsViewModelTests: XCTestCase {
    private var settingsRepo: MockSettingsRepository!
    private var cadenceRepo: MockCadenceRepository!
    private var groupRepo: MockGroupRepository!
    private var personRepo: MockPersonRepository!
    private var touchEventRepo: MockTouchEventRepository!
    private var sut: SettingsViewModel!

    override func setUp() async throws {
        try await super.setUp()
        settingsRepo = MockSettingsRepository()
        settingsRepo.settings = TestFactory.makeSettings()
        cadenceRepo = MockCadenceRepository()
        groupRepo = MockGroupRepository()
        personRepo = MockPersonRepository()
        touchEventRepo = MockTouchEventRepository()

        sut = SettingsViewModel(
            coreDataStack: CoreDataStack.make(inMemory: true, shouldSeedDefaults: false),
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo,
            notificationCenter: MockUserNotificationCenter()
        )
    }

    // MARK: - Export

    private func cleanupURLs(_ urls: [URL]) {
        for url in urls { try? FileManager.default.removeItem(at: url) }
    }

    func testExportContactsReturnsFileWithValidJSON() throws {
        personRepo.people = [
            TestFactory.makePerson(name: "Alice"),
            TestFactory.makePerson(name: "Bob")
        ]
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        let urls = sut.exportContacts()
        XCTAssertEqual(urls.count, 1)
        let data = try Data(contentsOf: urls[0])
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(ExportData.self, from: data)
        XCTAssertEqual(decoded.version, 3)
        XCTAssertEqual(decoded.people.count, 2)

        cleanupURLs(urls)
    }

    /// It closed without a word (#575).
    func testExport_saysSoWhenNothingCanBeWritten() {
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo,
            exportFolder: FileManager.default.temporaryDirectory.appendingPathComponent("missing-\(UUID().uuidString)")
        )
        defer { ToastCenter.shared.reset() }

        for format in ExportFormat.allCases {
            ToastCenter.shared.reset()
            XCTAssertTrue(sut.exportContacts(format: format).isEmpty)
            XCTAssertEqual(ToastCenter.shared.current?.message, SettingsViewModel.exportFailure)
        }
    }

    func testExportEmptyContactsReturnsEmptyArray() throws {
        let urls = sut.exportContacts()
        XCTAssertEqual(urls.count, 1)
        let data = try Data(contentsOf: urls[0])
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(ExportData.self, from: data)
        XCTAssertTrue(decoded.people.isEmpty)
        XCTAssertEqual(decoded.version, 3)

        cleanupURLs(urls)
    }

    func testExportIncludesGroupsAndTags() throws {
        let cadenceId = UUID()
        let tagId = UUID()
        cadenceRepo.cadences = [TestFactory.makeCadence(id: cadenceId, name: "Weekly")]
        groupRepo.groups = [TestFactory.makeGroup(id: tagId, name: "Work")]
        personRepo.people = [TestFactory.makePerson(name: "Alice", cadenceId: cadenceId, groupIds: [tagId])]
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        let urls = sut.exportContacts()
        let data = try Data(contentsOf: urls[0])
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(ExportData.self, from: data)

        XCTAssertEqual(decoded.cadences.count, 1)
        XCTAssertEqual(decoded.cadences.first?.name, "Weekly")
        XCTAssertEqual(decoded.cadences.first?.frequencyDays, 7)
        XCTAssertEqual(decoded.groups.count, 1)
        XCTAssertEqual(decoded.groups.first?.name, "Work")
        XCTAssertEqual(decoded.people.count, 1)

        cleanupURLs(urls)
    }

    func testExportDoesNotIncludeCnIdentifier() throws {
        personRepo.people = [TestFactory.makePerson(name: "Alice", cnIdentifier: "some-cn-id")]
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        let urls = sut.exportContacts()
        let data = try Data(contentsOf: urls[0])
        let jsonString = String(data: data, encoding: .utf8)!

        XCTAssertFalse(jsonString.contains("cnIdentifier"))
        XCTAssertFalse(jsonString.contains("some-cn-id"))

        cleanupURLs(urls)
    }

    // MARK: - CSV Export

    func testExportCSVReturnsTwoFilesWithHeaderAndRows() throws {
        let cadenceId = UUID()
        cadenceRepo.cadences = [TestFactory.makeCadence(id: cadenceId, name: "Weekly")]
        personRepo.people = [
            TestFactory.makePerson(name: "Alice", cadenceId: cadenceId),
            TestFactory.makePerson(name: "Bob", cadenceId: cadenceId)
        ]
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        let urls = sut.exportContacts(format: .csv)
        XCTAssertEqual(urls.count, 2, "Should return contacts CSV + history CSV")

        let contactsCSV = try String(contentsOf: urls[0], encoding: .utf8)
        let lines = contactsCSV.components(separatedBy: "\r\n")
        XCTAssertEqual(lines.first, "Name,Cadence,Groups,Status,Birthday,Last Touched,Last Touch Method,Paused,Notes,Touch Count")
        XCTAssertEqual(lines.count, 3) // header + 2 rows
        XCTAssertTrue(lines[1].contains("Alice"))
        XCTAssertTrue(lines[2].contains("Bob"))

        cleanupURLs(urls)
    }

    func testExportCSVEscapesCommasAndQuotes() throws {
        personRepo.people = [TestFactory.makePerson(name: "Smith, John")]
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        let urls = sut.exportContacts(format: .csv)
        let contactsCSV = try String(contentsOf: urls[0], encoding: .utf8)
        XCTAssertTrue(contactsCSV.contains("\"Smith, John\""))

        cleanupURLs(urls)
    }

    func testExportCSVEmptyContactsReturnsHeaderOnly() throws {
        let urls = sut.exportContacts(format: .csv)
        XCTAssertEqual(urls.count, 2)

        let contactsCSV = try String(contentsOf: urls[0], encoding: .utf8)
        let contactLines = contactsCSV.components(separatedBy: "\r\n")
        XCTAssertEqual(contactLines.count, 1) // header only

        let historyCSV = try String(contentsOf: urls[1], encoding: .utf8)
        let historyLines = historyCSV.components(separatedBy: "\r\n")
        XCTAssertEqual(historyLines.count, 1) // header only

        cleanupURLs(urls)
    }

    func testExportCSVIncludesTouchCountAndHistory() throws {
        let personId = UUID()
        let date1 = Date()
        let date2 = Date().addingTimeInterval(-86400)
        personRepo.people = [TestFactory.makePerson(id: personId, name: "Alice")]
        touchEventRepo.events = [
            TouchEvent(id: UUID(), personId: personId, at: date1, method: .call, notes: "First", timeOfDay: nil, createdAt: Date(), modifiedAt: Date()),
            TouchEvent(id: UUID(), personId: personId, at: date2, method: .text, notes: nil, timeOfDay: nil, createdAt: Date(), modifiedAt: Date())
        ]
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        let urls = sut.exportContacts(format: .csv)

        // Contacts CSV: touch count = 2
        let contactsCSV = try String(contentsOf: urls[0], encoding: .utf8)
        let dataRow = contactsCSV.components(separatedBy: "\r\n")[1]
        XCTAssertTrue(dataRow.hasSuffix(",2"))

        // History CSV: 2 event rows + header
        let historyCSV = try String(contentsOf: urls[1], encoding: .utf8)
        let historyLines = historyCSV.components(separatedBy: "\r\n")
        XCTAssertEqual(historyLines.count, 3) // header + 2 events
        XCTAssertTrue(historyLines[1].contains("Alice"))
        XCTAssertTrue(historyLines[2].contains("Alice"))

        cleanupURLs(urls)
    }

    func testExportCSVIncludesStatusColumn() throws {
        let cadenceId = UUID()
        // Cadence with 7-day frequency, 2-day warning
        cadenceRepo.cadences = [TestFactory.makeCadence(id: cadenceId, name: "Weekly", frequencyDays: 7)]
        // Person last touched 30 days ago — should be overdue
        let person = TestFactory.makePerson(name: "Alice", cadenceId: cadenceId, lastTouchAt: Date().addingTimeInterval(-30 * 86400))
        personRepo.people = [person]
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        let urls = sut.exportContacts(format: .csv)
        let contactsCSV = try String(contentsOf: urls[0], encoding: .utf8)
        let dataRow = contactsCSV.components(separatedBy: "\r\n")[1]
        XCTAssertTrue(dataRow.contains("Overdue"))

        cleanupURLs(urls)
    }

    func testExportCSVIncludesBirthdayColumn() throws {
        let person = TestFactory.makePerson(name: "Alice", birthday: Birthday(month: 3, day: 15, year: nil))
        personRepo.people = [person]
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        let urls = sut.exportContacts(format: .csv)
        let contactsCSV = try String(contentsOf: urls[0], encoding: .utf8)
        let dataRow = contactsCSV.components(separatedBy: "\r\n")[1]
        XCTAssertTrue(dataRow.contains("Mar 15"))

        cleanupURLs(urls)
    }

    func testExportJSONFormatDefaultWorks() throws {
        personRepo.people = [TestFactory.makePerson(name: "Alice")]
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        let urls = sut.exportContacts(format: .json)
        XCTAssertEqual(urls.count, 1)
        let data = try Data(contentsOf: urls[0])
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(ExportData.self, from: data)
        XCTAssertEqual(decoded.people.count, 1)

        cleanupURLs(urls)
    }

    func testParseImportFileLegacyFormat() async throws {
        // Create a legacy-format JSON ([ExportPerson] array)
        let legacyPeople = [
            ExportPerson(
                id: UUID(),
                displayName: "Alice",
                cadenceId: nil,
                cadenceName: nil,
                groupIds: [],
                groupNames: [],
                lastTouchAt: nil,
                isPaused: false,
                createdAt: Date(),
                modifiedAt: Date(),
                touchEvents: nil,
                birthday: nil,
                birthdayNotificationsEnabled: nil
            )
        ]
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(legacyPeople)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("legacy-test.json")
        try data.write(to: url, options: .atomic)

        let preview = await sut.parseImportFile(url: url)

        XCTAssertNotNil(preview)
        XCTAssertEqual(preview?.newPeople.count, 1)
        XCTAssertTrue(preview?.newCadences.isEmpty ?? false)
        XCTAssertTrue(preview?.newGroups.isEmpty ?? false)

        try? FileManager.default.removeItem(at: url)
    }

    func testParseImportFileNewFormatWithGroups() async throws {
        let cadenceId = UUID()
        let tagId = UUID()
        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [ExportCadence(id: cadenceId, name: "Custom Frequency", frequencyDays: 21, warningDays: 3, colorHex: nil, sortOrder: 0, isDefault: false)],
            groups: [ExportGroup(id: tagId, name: "Custom Cadence", colorHex: "#FF0000", sortOrder: 0)],
            people: [ExportPerson(
                id: UUID(),
                displayName: "Bob",
                cadenceId: cadenceId,
                cadenceName: "Custom Frequency",
                groupIds: [tagId],
                groupNames: ["Custom Cadence"],
                lastTouchAt: nil,
                isPaused: false,
                createdAt: Date(),
                modifiedAt: Date(),
                touchEvents: nil,
                birthday: nil,
                birthdayNotificationsEnabled: nil
            )]
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(exportData)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("new-format-test.json")
        try data.write(to: url, options: .atomic)

        let preview = await sut.parseImportFile(url: url)

        XCTAssertNotNil(preview)
        XCTAssertEqual(preview?.newPeople.count, 1)
        XCTAssertEqual(preview?.newCadences.count, 1)
        XCTAssertEqual(preview?.newCadences.first?.name, "Custom Frequency")
        XCTAssertEqual(preview?.newGroups.count, 1)
        XCTAssertEqual(preview?.newGroups.first?.name, "Custom Cadence")

        try? FileManager.default.removeItem(at: url)
    }

    func testImportMergesGroupsByName() async throws {
        // Set up existing group "Weekly"
        let existingGroupId = UUID()
        cadenceRepo.cadences = [TestFactory.makeCadence(id: existingGroupId, name: "Weekly")]
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        let importedGroupId = UUID()
        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [ExportCadence(id: importedGroupId, name: "weekly", frequencyDays: 7, warningDays: 2, colorHex: nil, sortOrder: 0, isDefault: true)],
            groups: [],
            people: [ExportPerson(
                id: UUID(),
                displayName: "Charlie",
                cadenceId: importedGroupId,
                cadenceName: "weekly",
                groupIds: [],
                groupNames: [],
                lastTouchAt: nil,
                isPaused: false,
                createdAt: Date(),
                modifiedAt: Date(),
                touchEvents: nil,
                birthday: nil,
                birthdayNotificationsEnabled: nil
            )]
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(exportData)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("merge-test.json")
        try data.write(to: url, options: .atomic)

        let preview = await sut.parseImportFile(url: url)

        XCTAssertNotNil(preview)
        // "weekly" matches existing "Weekly" — no new group created
        XCTAssertTrue(preview?.newCadences.isEmpty ?? false)
        // The imported cadence ID should map to existing cadence
        XCTAssertEqual(preview?.cadenceIdMap[importedGroupId], existingGroupId)

        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Demo Mode

    func testSetDemoModeEnabledUpdatesSettings() {
        sut.setDemoModeEnabled(true)

        XCTAssertTrue(sut.settings.demoModeEnabled)
        XCTAssertTrue(settingsRepo.settings?.demoModeEnabled == true)
    }

    func testSetDemoModeDisabledUpdatesSettings() {
        sut.setDemoModeEnabled(true)
        sut.setDemoModeEnabled(false)

        XCTAssertFalse(sut.settings.demoModeEnabled)
        XCTAssertFalse(settingsRepo.settings?.demoModeEnabled == true)
    }

    // Sample data and Fresh Start write through a background context, not the
    // repositories, so they have to use the stack the view model was given.

    private func makeViewModel(coreDataStack: CoreDataStack) -> SettingsViewModel {
        SettingsViewModel(
            coreDataStack: coreDataStack,
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo,
            notificationCenter: MockUserNotificationCenter()
        )
    }

    func testSampleDataGoesIntoTheInjectedStore() async throws {
        let stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: true)
        let people = CoreDataPersonRepository(context: stack.viewContext)
        let vm = makeViewModel(coreDataStack: stack)

        vm.setDemoModeEnabled(true)

        let deadline = Date().addingTimeInterval(5)
        while people.fetchAll().isEmpty, Date() < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertFalse(people.fetchAll().isEmpty)
        XCTAssertTrue(people.fetchAll().allSatisfy(\.isDemoData))
    }

    func testFreshStartResetsPeopleInTheInjectedStore() async throws {
        let stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: false)
        let people = CoreDataPersonRepository(context: stack.viewContext)
        let lastYear = Date().addingTimeInterval(-365 * 86_400)
        let person = TestFactory.makePerson(name: "Sample Person", lastTouchAt: lastYear)
        try people.save(person)

        await makeViewModel(coreDataStack: stack).resetAllFrequencies()

        let saved = try XCTUnwrap(people.fetch(id: person.id)?.lastTouchAt)
        XCTAssertGreaterThan(saved, lastYear.addingTimeInterval(86_400))
    }

    // MARK: - Settings Persistence

    func testSetThemePersists() {
        sut.setTheme(.dark)

        XCTAssertEqual(sut.settings.theme, .dark)
        XCTAssertEqual(settingsRepo.settings?.theme, .dark)
    }

    func testSetBreachTimePersists() {
        let time = LocalTime(hour: 9, minute: 30)
        sut.setBreachTime(time)

        XCTAssertEqual(sut.settings.breachTimeOfDay, time)
        XCTAssertEqual(settingsRepo.settings?.breachTimeOfDay, time)
    }

    func testSetDigestEnabledPersists() async {
        await sut.setDigestEnabled(true)

        XCTAssertTrue(sut.settings.digestEnabled)
        XCTAssertTrue(settingsRepo.settings?.digestEnabled == true)
    }

    func testSetDigestDayPersists() {
        sut.setDigestDay(.monday)

        XCTAssertEqual(sut.settings.digestDay, .monday)
        XCTAssertEqual(settingsRepo.settings?.digestDay, .monday)
    }

    func testSetDigestTimePersists() {
        let time = LocalTime(hour: 10, minute: 0)
        sut.setDigestTime(time)

        XCTAssertEqual(sut.settings.digestTime, time)
        XCTAssertEqual(settingsRepo.settings?.digestTime, time)
    }

    func testSetNotificationGroupingPersists() {
        sut.setNotificationGrouping(.perPerson)

        XCTAssertEqual(sut.settings.notificationGrouping, .perPerson)
        XCTAssertEqual(settingsRepo.settings?.notificationGrouping, .perPerson)
    }

    // MARK: - Load Counts

    func testLoadRefreshesGroupTagPausedCounts() {
        cadenceRepo.cadences = [
            TestFactory.makeCadence(name: "Weekly"),
            TestFactory.makeCadence(name: "Monthly"),
            TestFactory.makeCadence(name: "Quarterly")
        ]
        groupRepo.groups = [
            TestFactory.makeGroup(name: "Work"),
            TestFactory.makeGroup(name: "Family")
        ]
        personRepo.people = [
            TestFactory.makePerson(name: "Active"),
            TestFactory.makePerson(name: "Paused", isPaused: true)
        ]

        sut.load()

        XCTAssertEqual(sut.cadencesCount, 3)
        XCTAssertEqual(sut.groupsCount, 2)
        XCTAssertEqual(sut.pausedCount, 1)
    }

    // MARK: - Import Dedup (Name-Based Fallback)

    func testReimportByNameDoesNotCreateDuplicate() async throws {
        // Existing tracked person with unique name
        let existingId = UUID()
        personRepo.people = [TestFactory.makePerson(id: existingId, name: "Alice Smith")]
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        // Import file has same name but different UUID (simulating re-export/re-import)
        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [],
            groups: [],
            people: [ExportPerson(
                id: UUID(), // Different UUID
                displayName: "Alice Smith",
                cadenceId: nil,
                cadenceName: nil,
                groupIds: [],
                groupNames: [],
                lastTouchAt: nil,
                isPaused: false,
                createdAt: Date(),
                modifiedAt: Date(),
                touchEvents: nil,
                birthday: nil,
                birthdayNotificationsEnabled: nil
            )]
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(exportData)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("dedup-name-test.json")
        try data.write(to: url, options: .atomic)

        let preview = await sut.parseImportFile(url: url)

        XCTAssertNotNil(preview)
        // Name-only fallback: single tracked person with name "Alice Smith" → auto-match
        XCTAssertTrue(preview?.newPeople.isEmpty ?? false, "Should NOT create new person — matched by name")
        XCTAssertEqual(preview?.updatedPeople.count, 1, "Should classify as updated person")
        XCTAssertEqual(preview?.remappedIds.values.first, existingId, "Should remap to existing person ID")

        try? FileManager.default.removeItem(at: url)
    }

    func testReimportWithDuplicateNamesCreatesNew() async throws {
        // Two tracked people with the same name
        personRepo.people = [
            TestFactory.makePerson(name: "John Smith"),
            TestFactory.makePerson(name: "John Smith")
        ]
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [],
            groups: [],
            people: [ExportPerson(
                id: UUID(),
                displayName: "John Smith",
                cadenceId: nil,
                cadenceName: nil,
                groupIds: [],
                groupNames: [],
                lastTouchAt: nil,
                isPaused: false,
                createdAt: Date(),
                modifiedAt: Date(),
                touchEvents: nil,
                birthday: nil,
                birthdayNotificationsEnabled: nil
            )]
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(exportData)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("dedup-ambiguous-test.json")
        try data.write(to: url, options: .atomic)

        let preview = await sut.parseImportFile(url: url)

        XCTAssertNotNil(preview)
        // Two tracked "John Smith" and no CN match in test env → classified as new (not ambiguous,
        // because CN matching requires contacts access which tests don't have)
        XCTAssertEqual(preview?.newPeople.count, 1, "Ambiguous name without CN match → new contact")

        try? FileManager.default.removeItem(at: url)
    }

    func testReimportByUUIDMatchClassifiesAsUpdated() async throws {
        let existingId = UUID()
        personRepo.people = [TestFactory.makePerson(id: existingId, name: "Bob")]
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [],
            groups: [],
            people: [ExportPerson(
                id: existingId, // Same UUID
                displayName: "Bob",
                cadenceId: nil,
                cadenceName: nil,
                groupIds: [],
                groupNames: [],
                lastTouchAt: nil,
                isPaused: false,
                createdAt: Date(),
                modifiedAt: Date(),
                touchEvents: nil,
                birthday: nil,
                birthdayNotificationsEnabled: nil
            )]
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(exportData)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("dedup-uuid-test.json")
        try data.write(to: url, options: .atomic)

        let preview = await sut.parseImportFile(url: url)

        XCTAssertNotNil(preview)
        XCTAssertTrue(preview?.newPeople.isEmpty ?? false)
        XCTAssertEqual(preview?.updatedPeople.count, 1, "UUID match → updated person")
        // No remapping needed for UUID match
        XCTAssertTrue(preview?.remappedIds.isEmpty ?? false)

        try? FileManager.default.removeItem(at: url)
    }

    func testReimportDoesNotCountExistingTouchEventsAsNew() async throws {
        let personId = UUID()
        let cal = Calendar.current
        let touchDate = cal.date(byAdding: .day, value: -3, to: Date())!

        // Existing tracked person with one touch event
        let person = TestFactory.makePerson(id: personId, name: "Alice Smith")
        personRepo.people = [person]

        let existingEvent = TouchEvent(
            id: UUID(),
            personId: personId,
            at: touchDate,
            method: .call,
            notes: "Caught up",
            timeOfDay: nil,
            createdAt: touchDate,
            modifiedAt: touchDate
        )
        touchEventRepo.events = [existingEvent]

        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo
        )

        // Export file with same person (different UUID) and same event
        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [],
            groups: [],
            people: [ExportPerson(
                id: UUID(),
                displayName: "Alice Smith",
                cadenceId: nil,
                cadenceName: nil,
                groupIds: [],
                groupNames: [],
                lastTouchAt: touchDate,
                isPaused: false,
                createdAt: Date(),
                modifiedAt: Date(),
                touchEvents: [
                    ExportTouchEvent(id: UUID(), at: touchDate, method: "Call", notes: "Caught up")
                ],
                birthday: nil,
                birthdayNotificationsEnabled: nil
            )]
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(exportData)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("dedup-test.json")
        try data.write(to: url, options: .atomic)

        let preview = await sut.parseImportFile(url: url)

        XCTAssertNotNil(preview)
        XCTAssertEqual(preview?.touchEventCount, 1, "File contains 1 total event")
        XCTAssertEqual(preview?.newTouchEventCount, 0, "Event already exists — should not count as new")
        XCTAssertEqual(preview?.updatedPeople.count, 1, "Alice should match by name")

        try? FileManager.default.removeItem(at: url)
    }

    func testImportPreviewIncludesTouchEventCount() async throws {
        let exportData = ExportData(
            version: 2,
            exportedAt: Date(),
            cadences: [],
            groups: [],
            people: [ExportPerson(
                id: UUID(),
                displayName: "Eve",
                cadenceId: nil,
                cadenceName: nil,
                groupIds: [],
                groupNames: [],
                lastTouchAt: Date(),
                isPaused: false,
                createdAt: Date(),
                modifiedAt: Date(),
                touchEvents: [
                    ExportTouchEvent(id: UUID(), at: Date(), method: "call", notes: "Caught up"),
                    ExportTouchEvent(id: UUID(), at: Date(), method: "message", notes: nil)
                ],
                birthday: nil,
                birthdayNotificationsEnabled: nil
            )]
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(exportData)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("events-count-test.json")
        try data.write(to: url, options: .atomic)

        let preview = await sut.parseImportFile(url: url)

        XCTAssertNotNil(preview)
        XCTAssertEqual(preview?.touchEventCount, 2)
        XCTAssertEqual(preview?.newTouchEventCount, 2, "New person — all events should be new")

        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Avatar style (#518)

    private func makeAvatarStore() throws -> (AvatarStyleStore, UserDefaults, String) {
        let suite = "SettingsViewModelTests.avatar.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        return (AvatarStyleStore(defaults: defaults), defaults, suite)
    }

    private func makeViewModel(avatarStyleStore: AvatarStyleStore) -> SettingsViewModel {
        SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo,
            notificationCenter: MockUserNotificationCenter(),
            avatarStyleStore: avatarStyleStore
        )
    }

    func testSetAvatarStyleWritesStoreAndPublishes() throws {
        let (store, defaults, suite) = try makeAvatarStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let vm = makeViewModel(avatarStyleStore: store)
        XCTAssertEqual(vm.avatarStyle, .stamp)

        vm.setAvatarStyle(.circle)

        XCTAssertEqual(store.style, .circle)
        XCTAssertEqual(vm.avatarStyle, .circle)
    }

    func testAvatarStyleReadsStoredValueOnInit() throws {
        let (store, defaults, suite) = try makeAvatarStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        store.style = .circle

        let vm = makeViewModel(avatarStyleStore: store)

        XCTAssertEqual(vm.avatarStyle, .circle)
    }

    func testSetAvatarStyleBackToStampRestoresDefault() throws {
        let (store, defaults, suite) = try makeAvatarStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let vm = makeViewModel(avatarStyleStore: store)

        vm.setAvatarStyle(.circle)
        vm.setAvatarStyle(.stamp)

        XCTAssertEqual(store.style, .stamp)
        XCTAssertEqual(vm.avatarStyle, .stamp)
    }

    // MARK: - Show nicknames (#521)

    private func makeNicknameStore() throws -> (NicknameDisplayStore, UserDefaults, String) {
        let suite = "SettingsViewModelTests.nickname.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        return (NicknameDisplayStore(defaults: defaults), defaults, suite)
    }

    private func makeViewModel(nicknameStore: NicknameDisplayStore) -> SettingsViewModel {
        SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo,
            notificationCenter: MockUserNotificationCenter(),
            nicknameDisplayStore: nicknameStore
        )
    }

    func testShowsNicknamesDefaultsOnAndReadsStoredValue() throws {
        let (store, defaults, suite) = try makeNicknameStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertTrue(makeViewModel(nicknameStore: store).showsNicknames)

        store.showsNicknames = false
        XCTAssertFalse(makeViewModel(nicknameStore: store).showsNicknames)
    }

    func testSetShowsNicknamesWritesStorePublishesAndPostsSettingsDidChange() throws {
        let (store, defaults, suite) = try makeNicknameStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let vm = makeViewModel(nicknameStore: store)
        let posted = XCTNSNotificationExpectation(name: .settingsDidChange)

        vm.setShowsNicknames(false)

        XCTAssertFalse(store.showsNicknames)
        XCTAssertFalse(vm.showsNicknames)
        wait(for: [posted], timeout: 1)
    }

    func testSetShowsNicknamesUnchangedDoesNotPost() throws {
        let (store, defaults, suite) = try makeNicknameStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let vm = makeViewModel(nicknameStore: store)
        let notPosted = XCTNSNotificationExpectation(name: .settingsDidChange)
        notPosted.isInverted = true

        vm.setShowsNicknames(true)

        wait(for: [notPosted], timeout: 0.3)
        XCTAssertTrue(store.showsNicknames)
    }

    func testSetShowsNicknamesBackOnRestoresDefault() throws {
        let (store, defaults, suite) = try makeNicknameStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let vm = makeViewModel(nicknameStore: store)

        vm.setShowsNicknames(false)
        vm.setShowsNicknames(true)

        XCTAssertTrue(store.showsNicknames)
        XCTAssertTrue(vm.showsNicknames)
    }

    // MARK: - Erase all data (#536)

    private func makeEraseSUT(_ eraseAll: @escaping @MainActor () async throws -> Void) -> SettingsViewModel {
        SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo,
            notificationCenter: MockUserNotificationCenter(),
            eraseAll: eraseAll
        )
    }

    func testEraseAllData_runsOnceEvenWhenTappedTwice() async {
        var runs = 0
        var viewModel: SettingsViewModel!
        viewModel = makeEraseSUT {
            runs += 1
            XCTAssertFalse(viewModel.canEraseAllData, "the row is off while it runs")
            await viewModel.eraseAllData()
        }
        XCTAssertTrue(viewModel.canEraseAllData)
        ToastCenter.shared.reset() // other tests share it

        await viewModel.eraseAllData()

        XCTAssertEqual(runs, 1)
        XCTAssertTrue(viewModel.canEraseAllData)
        XCTAssertNil(ToastCenter.shared.current)
    }

    /// Home, Contacts and Settings each import through their own view model.
    func testImport_reportsItselfToTheSharedActivity() async {
        let activity = StoreWriteActivity()
        let stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: true)
        let viewModel = SettingsViewModel(
            coreDataStack: stack,
            settingsRepository: settingsRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            personRepository: personRepo,
            touchEventRepository: touchEventRepo,
            notificationCenter: MockUserNotificationCenter(),
            writeActivity: activity
        )
        var wasBusy = false
        let watch = viewModel.$isImporting.dropFirst().sink { importing in
            if !importing { wasBusy = activity.isBusy }
        }

        await viewModel.importSelectedContacts([ContactSummary(identifier: "cn-1", displayName: "Sample Person", initials: "SP")])

        XCTAssertTrue(wasBusy, "busy until the import is done")
        XCTAssertFalse(activity.isBusy)
        watch.cancel()
    }

    /// Settings changed on the Settings tab while Home still held the old copy (#588).
    func testImport_keepsSettingsChangedOnAnotherScreen() async throws {
        let stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: true)
        func makeViewModel() -> SettingsViewModel {
            SettingsViewModel(
                coreDataStack: stack, settingsRepository: settingsRepo, cadenceRepository: cadenceRepo,
                groupRepository: groupRepo, personRepository: personRepo, touchEventRepository: touchEventRepo,
                notificationCenter: MockUserNotificationCenter(), writeActivity: StoreWriteActivity()
            )
        }
        let home = makeViewModel()
        let settingsTab = makeViewModel()
        defer { AnalyticsService.resetForTesting() }
        settingsTab.setTheme(.dark)
        settingsTab.setHideContactNamesInNotifications(true)
        settingsTab.setAnalyticsEnabled(false)

        await home.importSelectedContacts([ContactSummary(identifier: "cn-1", displayName: "Sample Person", initials: "SP")])

        let stored = try XCTUnwrap(settingsRepo.fetch())
        XCTAssertEqual(stored.theme, .dark)
        XCTAssertTrue(stored.hideContactNamesInNotifications)
        XCTAssertFalse(stored.analyticsEnabled)
        XCTAssertNotNil(stored.lastContactsSyncAt)
    }

    /// `sut`'s store has no frequency to give anyone, so nobody is saved (#575).
    func testImport_saysSoWhenNobodyWasSaved() async {
        let sample = ContactSummary(identifier: "cn-1", displayName: "Sample Person", initials: "SP")
        sut.pendingNewContacts = [sample]
        ToastCenter.shared.reset()
        defer { ToastCenter.shared.reset() }
        let synced = expectation(forNotification: .contactsDidSync, object: nil)
        synced.isInverted = true

        let saved = await sut.importSelectedContacts([sample])

        XCTAssertFalse(saved)
        XCTAssertEqual(ToastCenter.shared.current?.message, AppError.saveFailed("Contacts").message)
        XCTAssertEqual(sut.pendingNewContacts.map(\.identifier), ["cn-1"])
        XCTAssertNil(settingsRepo.settings?.lastContactsSyncAt)
        await fulfillment(of: [synced], timeout: 0.1)
    }

    func testEraseAllData_saysSoWhenNothingWasRemoved() async {
        struct EraseFailure: Error {}
        let viewModel = makeEraseSUT { throw EraseFailure() }
        defer { ToastCenter.shared.reset() }

        await viewModel.eraseAllData()

        XCTAssertEqual(ToastCenter.shared.current?.message, SettingsEraseRow.failure)
        XCTAssertTrue(viewModel.canEraseAllData, "so it can be tried again")
    }
}

// MARK: - Notification authorization (#409)

@MainActor
final class SettingsViewModelAuthorizationTests: XCTestCase {
    private var settingsRepo: MockSettingsRepository!
    private var center: MockUserNotificationCenter!
    private var sut: SettingsViewModel!

    override func setUp() async throws {
        try await super.setUp()
        settingsRepo = MockSettingsRepository()
        settingsRepo.settings = TestFactory.makeSettings()
        center = MockUserNotificationCenter()
        sut = SettingsViewModel(
            settingsRepository: settingsRepo,
            cadenceRepository: MockCadenceRepository(),
            groupRepository: MockGroupRepository(),
            personRepository: MockPersonRepository(),
            touchEventRepository: MockTouchEventRepository(),
            notificationCenter: center
        )
    }

    /// People added just before are still being saved when the prompt is up. The
    /// save puts the stored settings back, which must not undo the Allow.
    func testReminderTurnedOn_whileAddedPeopleAreStillSaving_staysOn() async throws {
        let toggles: [(String, (SettingsViewModel) async -> Void, KeyPath<AppSettings, Bool>)] = [
            ("daily", { await $0.setNotificationsEnabled(true) }, \.notificationsEnabled),
            ("digest", { await $0.setDigestEnabled(true) }, \.digestEnabled),
            ("birthdays", { await $0.setBirthdayNotificationsEnabled(true) }, \.birthdayNotificationsEnabled),
        ]
        for (name, turnOn, field) in toggles {
            let stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: true)
            let repo = CoreDataAppSettingsRepository(context: stack.viewContext)
            let prompt = MockUserNotificationCenter()
            prompt.status = .notDetermined
            let settings = SettingsViewModel(
                coreDataStack: stack, settingsRepository: repo,
                cadenceRepository: CoreDataCadenceRepository(context: stack.viewContext),
                groupRepository: CoreDataGroupRepository(context: stack.viewContext),
                personRepository: CoreDataPersonRepository(context: stack.viewContext),
                touchEventRepository: CoreDataTouchEventRepository(context: stack.viewContext),
                notificationCenter: prompt, writeActivity: StoreWriteActivity()
            )
            prompt.duringRequest = {
                await settings.importSelectedContacts([ContactSummary(identifier: "cn-1", displayName: "Sample Person", initials: "SP")])
            }

            await turnOn(settings)

            XCTAssertEqual(repo.fetch()?[keyPath: field], true, "\(name), stored")
            XCTAssertTrue(settings.settings[keyPath: field], "\(name), shown")
            XCTAssertNotNil(repo.fetch()?.lastContactsSyncAt, "the import ran")
        }
    }

    /// Off again before iOS has answered: the last tap wins.
    func testReminderTurnedOnAndOffBeforeTheAnswer_staysOff() async {
        let toggles: [(String, @MainActor (SettingsViewModel, Bool) async -> Void, KeyPath<AppSettings, Bool>)] = [
            ("daily", { await $0.setNotificationsEnabled($1) }, \.notificationsEnabled),
            ("digest", { await $0.setDigestEnabled($1) }, \.digestEnabled),
            ("birthdays", { await $0.setBirthdayNotificationsEnabled($1) }, \.birthdayNotificationsEnabled),
        ]
        for (name, set, field) in toggles {
            for allowed in [true, false] {
                center.status = .notDetermined
                center.grantOnRequest = allowed
                let settings = sut!
                center.duringRequest = { await set(settings, false) }

                await set(settings, true)

                XCTAssertFalse(settings.settings[keyPath: field], "\(name), allowed \(allowed)")
            }
        }
    }

    func testEnsureAuthorizedRequestsWhenNotDetermined() async {
        center.status = .notDetermined
        center.grantOnRequest = true

        let ok = await sut.ensureAuthorized()

        XCTAssertTrue(ok)
        XCTAssertEqual(center.requestAuthorizationCallCount, 1)
        XCTAssertFalse(sut.notificationsDeniedInSystem)
    }

    func testEnsureAuthorizedDoesNotRequestWhenDenied() async {
        center.status = .denied

        let ok = await sut.ensureAuthorized()

        XCTAssertFalse(ok)
        XCTAssertEqual(center.requestAuthorizationCallCount, 0)
        XCTAssertTrue(sut.notificationsDeniedInSystem)
    }

    func testEnsureAuthorizedDoesNotRequestWhenAlreadyAuthorized() async {
        center.status = .authorized

        let ok = await sut.ensureAuthorized()

        XCTAssertTrue(ok)
        XCTAssertEqual(center.requestAuthorizationCallCount, 0)
    }

    func testEnsureAuthorizedFalseWhenPromptDeclined() async {
        center.status = .notDetermined
        center.grantOnRequest = false

        let ok = await sut.ensureAuthorized()

        XCTAssertFalse(ok)
        XCTAssertEqual(center.requestAuthorizationCallCount, 1)
        XCTAssertTrue(sut.notificationsDeniedInSystem)
    }

    func testBirthdayToggleOnRequestsPermissionAndStaysOnWhenGranted() async {
        center.status = .notDetermined
        center.grantOnRequest = true

        await sut.setBirthdayNotificationsEnabled(true)

        XCTAssertEqual(center.requestAuthorizationCallCount, 1)
        XCTAssertTrue(sut.settings.birthdayNotificationsEnabled)
        XCTAssertTrue(settingsRepo.settings?.birthdayNotificationsEnabled ?? false)
    }

    /// "Erase all data" can land while the system prompt is up (#536).
    func testToggleAnsweredAfterEraseDoesNotPutOldSettingsBack() async {
        center.status = .notDetermined
        center.grantOnRequest = true
        let repo = settingsRepo!
        let erased = AppSettingsDefaults.defaultSettings()
        center.duringRequest = {
            repo.settings = erased
            NotificationCenter.default.post(name: .dataDidErase, object: nil)
        }

        await sut.setNotificationsEnabled(true)

        XCTAssertEqual(center.requestAuthorizationCallCount, 1)
        XCTAssertEqual(settingsRepo.settings, erased)
    }

    func testBirthdayToggleStaysOffWhenDenied() async {
        center.status = .denied

        await sut.setBirthdayNotificationsEnabled(true)

        XCTAssertEqual(center.requestAuthorizationCallCount, 0)
        XCTAssertFalse(sut.settings.birthdayNotificationsEnabled)
        XCTAssertFalse(sut.effectiveBirthdayNotificationsEnabled)
        XCTAssertTrue(sut.showNotificationsSettingsAlert)
    }

    func testDigestToggleStaysOffWhenDenied() async {
        center.status = .denied

        await sut.setDigestEnabled(true)

        XCTAssertFalse(sut.settings.digestEnabled)
        XCTAssertFalse(sut.effectiveDigestEnabled)
        XCTAssertTrue(sut.showNotificationsSettingsAlert)
    }

    func testStoredOnToggleShowsOffWhenNeverAsked() async {
        // e.g. settings restored to a new device: nothing is scheduled, so no "on".

        var stored = TestFactory.makeSettings(birthdayNotificationsEnabled: true)
        stored.notificationsEnabled = true
        settingsRepo.settings = stored
        sut.load()
        center.status = .notDetermined

        await sut.refreshAuthorization()

        XCTAssertFalse(sut.effectiveNotificationsEnabled)
        XCTAssertFalse(sut.effectiveBirthdayNotificationsEnabled)
        XCTAssertFalse(sut.notificationsDeniedInSystem)
        XCTAssertTrue(sut.settings.notificationsEnabled)
    }

    func testDigestReadsOffWhileDailyRemindersAreOff() async {
        var stored = TestFactory.makeSettings()
        stored.notificationsEnabled = true
        stored.digestEnabled = true
        settingsRepo.settings = stored
        sut.load()
        center.status = .authorized
        await sut.refreshAuthorization()
        XCTAssertTrue(sut.effectiveDigestEnabled)

        await sut.setNotificationsEnabled(false)

        XCTAssertFalse(sut.effectiveDigestEnabled, "The scheduler never sends the digest without Daily Reminders")
        XCTAssertTrue(sut.settings.digestEnabled, "The stored choice comes back when Daily Reminders are turned on")
    }

    func testToggleStaysOnWhileSystemPromptIsUp() async {
        sut.load()
        center.status = .notDetermined
        await sut.refreshAuthorization()
        let viewModel = sut!
        let seen = expectation(description: "prompt")
        center.duringRequest = { @MainActor in
            XCTAssertTrue(viewModel.effectiveNotificationsEnabled)
            seen.fulfill()
        }

        await sut.setNotificationsEnabled(true)

        await fulfillment(of: [seen], timeout: 1)
        XCTAssertTrue(sut.effectiveNotificationsEnabled)
    }

    func testDeniedPromptRestoresOnlyTheToggledSetting() async {
        sut.load()
        center.status = .notDetermined
        center.grantOnRequest = false
        let viewModel = sut!
        center.duringRequest = { @MainActor in viewModel.setDigestDay(.monday) }

        await sut.setDigestEnabled(true)

        XCTAssertFalse(sut.settings.digestEnabled)
        XCTAssertEqual(sut.settings.digestDay, .monday)
        XCTAssertEqual(settingsRepo.settings?.digestEnabled, false)
    }

    func testToggleTapWhileDeniedKeepsStoredPreference() async {
        var stored = TestFactory.makeSettings(birthdayNotificationsEnabled: true)
        stored.digestEnabled = true
        settingsRepo.settings = stored
        sut.load()
        center.status = .denied
        await sut.refreshAuthorization()

        await sut.setDigestEnabled(true)
        await sut.setBirthdayNotificationsEnabled(true)

        XCTAssertTrue(sut.settings.digestEnabled)
        XCTAssertTrue(sut.settings.birthdayNotificationsEnabled)
        XCTAssertTrue(settingsRepo.settings?.digestEnabled ?? false)
        XCTAssertTrue(settingsRepo.settings?.birthdayNotificationsEnabled ?? false)
        XCTAssertFalse(sut.effectiveDigestEnabled)
        XCTAssertTrue(sut.showNotificationsSettingsAlert)
    }

    func testDailyToggleOnRequestsWhenNotDetermined() async {
        center.status = .notDetermined
        center.grantOnRequest = true

        await sut.setNotificationsEnabled(true)

        XCTAssertEqual(center.requestAuthorizationCallCount, 1)
        XCTAssertTrue(sut.settings.notificationsEnabled)
    }

    func testTogglingOffNeverRequestsPermission() async {
        center.status = .notDetermined
        await sut.setBirthdayNotificationsEnabled(false)
        await sut.setDigestEnabled(false)
        await sut.setNotificationsEnabled(false)

        XCTAssertEqual(center.requestAuthorizationCallCount, 0)
    }

    func testRefreshAuthorizationReflectsSystemStateAndHidesStoredOnToggles() async throws {
        var stored = TestFactory.makeSettings(birthdayNotificationsEnabled: true)
        stored.digestEnabled = true
        stored.notificationsEnabled = true
        settingsRepo.settings = stored
        sut.load()
        center.status = .denied

        await sut.refreshAuthorization()

        XCTAssertTrue(sut.notificationsDeniedInSystem)
        XCTAssertFalse(sut.effectiveNotificationsEnabled)
        XCTAssertFalse(sut.effectiveDigestEnabled)
        XCTAssertFalse(sut.effectiveBirthdayNotificationsEnabled)
        // Stored preference is untouched so re-enabling in iOS Settings restores it.
        XCTAssertTrue(sut.settings.birthdayNotificationsEnabled)

        center.status = .authorized
        await sut.refreshAuthorization()

        XCTAssertFalse(sut.notificationsDeniedInSystem)
        XCTAssertTrue(sut.effectiveBirthdayNotificationsEnabled)
    }
}
