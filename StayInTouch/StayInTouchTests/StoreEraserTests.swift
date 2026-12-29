//
//  StoreEraserTests.swift
//  KeepInTouchTests
//
//  "Erase all data" on a real store (#536): what goes, what comes back as on
//  a new install, and what must survive.
//

import CoreData
import SQLite3
import XCTest
@testable import StayInTouch

@MainActor
final class StoreEraserTests: XCTestCase {
    private var stack: CoreDataStack!
    private var dependencies: AppDependencies!

    override func setUp() async throws {
        try await super.setUp()
        stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: false)
        dependencies = AppDependencies(context: stack.viewContext)
        try DefaultDataSeeder(context: stack.viewContext).seedIfNeeded()
    }

    private func erase() throws {
        try StoreEraser(context: stack.viewContext).eraseAll()
    }

    /// People, history, sample data, a custom frequency and group, and
    /// settings changed from their defaults.
    private func fillStore(grandfathered: Bool = false, analytics: Bool = true) throws {
        let cadence = TestFactory.makeCadence(id: UUID())
        let group = TestFactory.makeGroup(id: UUID(), name: "Sample Group")
        try dependencies.cadenceRepository.save(cadence)
        try dependencies.groupRepository.save(group)
        for index in 0..<3 {
            let person = TestFactory.makePerson(name: "Sample \(index)", cadenceId: cadence.id, groupIds: [group.id])
            try dependencies.personRepository.save(person)
            try dependencies.touchEventRepository.save(TestFactory.makeTouchEvent(personId: person.id))
        }
        DemoDataSeeder(context: stack.viewContext).seedIfNeeded()
        var settings = try XCTUnwrap(dependencies.settingsRepository.fetch())
        settings.theme = .dark
        settings.notificationsEnabled = true
        settings.birthdayNotificationsEnabled = true
        settings.hideContactNamesInNotifications = true
        settings.demoModeEnabled = true
        settings.lastContactsSyncAt = Date()
        settings.onboardingCompleted = true
        settings.tutorialCompleted = true
        settings.tutorialVersion = "1"
        settings.lastSeenAppVersion = "0.5.0"
        settings.isGrandfathered = grandfathered
        settings.proStatusEvaluated = true
        settings.analyticsEnabled = analytics
        settings.analyticsAnswered = true
        try dependencies.settingsRepository.save(settings)
    }

    private func count(_ entity: String) throws -> Int {
        try stack.viewContext.count(for: NSFetchRequest<NSManagedObject>(entityName: entity))
    }

    func testErase_removesPeopleHistoryAndSampleData() throws {
        try fillStore()
        XCTAssertGreaterThan(try count("Person"), 3, "sample people were added too")

        try erase()

        XCTAssertEqual(try count("Person"), 0)
        XCTAssertEqual(try count("TouchEvent"), 0)
    }

    func testErase_leavesOnlyTheStarterFrequenciesAndGroups() throws {
        try fillStore()

        try erase()

        XCTAssertEqual(
            dependencies.cadenceRepository.fetchAll().map(\.name).sorted(),
            ["Bi-Weekly", "Monthly", "Quarterly", "Weekly"]
        )
        XCTAssertEqual(
            dependencies.groupRepository.fetchAll().map(\.name).sorted(),
            ["Family", "Friend", "Mentor", "Work"]
        )
    }

    /// Deleted starter groups stay deleted (#589), but an erase starts over.
    func testErase_bringsBackStarterGroupsThatWereDeleted() throws {
        for group in dependencies.groupRepository.fetchAll() {
            try dependencies.groupRepository.delete(id: group.id)
        }

        try erase()

        XCTAssertEqual(
            dependencies.groupRepository.fetchAll().map(\.name).sorted(),
            ["Family", "Friend", "Mentor", "Work"]
        )
    }

    func testErase_putsSettingsBackToANewInstall() throws {
        try fillStore()

        try erase()

        var expected = AppSettingsDefaults.defaultSettings()
        expected.proStatusEvaluated = true
        // The answer about analytics is kept.
        expected.analyticsEnabled = true
        expected.analyticsAnswered = true
        XCTAssertEqual(try count("AppSettings"), 1)
        XCTAssertEqual(dependencies.settingsRepository.fetch(), expected)
        XCTAssertFalse(expected.onboardingCompleted, "so onboarding shows again")
    }

    func testErase_keepsTheAnalyticsChoice_soItIsNotAskedAgain() throws {
        for choice in [true, false] {
            try fillStore(analytics: choice)

            try erase()

            XCTAssertEqual(dependencies.settingsRepository.fetch()?.analyticsEnabled, choice)
            XCTAssertEqual(dependencies.settingsRepository.fetch()?.analyticsAnswered, true)
        }
    }

    // MARK: - Pro

    /// Finishes onboarding again, relaunches, and reports what launch decides.
    private func isProAfterOnboardingAndRelaunch() throws -> Bool {
        var settings = try XCTUnwrap(dependencies.settingsRepository.fetch())
        settings.onboardingCompleted = true
        try dependencies.settingsRepository.save(settings)
        return EntitlementBootstrap(settingsRepository: dependencies.settingsRepository, grantsProForTesting: false)
            .run(writeCache: { _ in })
    }

    func testErase_keepsProForPeopleFromBeforeItWasPaid() throws {
        try fillStore(grandfathered: true)

        try erase()

        XCTAssertEqual(dependencies.settingsRepository.fetch()?.isGrandfathered, true)
        XCTAssertTrue(try isProAfterOnboardingAndRelaunch())
    }

    func testErase_neverGivesProToAFreeUser() throws {
        try fillStore(grandfathered: false)

        try erase()

        XCTAssertFalse(try isProAfterOnboardingAndRelaunch())
    }

    /// The launch decision was never saved: settle it from the settings being
    /// erased, not from the empty ones that replace them.
    func testErase_settlesAnUndecidedProStatusFirst() throws {
        try fillStore()
        var settings = try XCTUnwrap(dependencies.settingsRepository.fetch())
        settings.proStatusEvaluated = false
        try dependencies.settingsRepository.save(settings)

        try erase()

        XCTAssertEqual(dependencies.settingsRepository.fetch()?.isGrandfathered, true)
        XCTAssertEqual(dependencies.settingsRepository.fetch()?.proStatusEvaluated, true)
    }

    // MARK: - The file itself

    /// Deleted rows stay in the database file and its log until something
    /// overwrites them, and device backups copy both.
    func testErase_leavesNoTraceOfAPersonInTheFiles() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("erase-store-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let container = NSPersistentContainer(name: "StayInTouch", managedObjectModel: stack.container.managedObjectModel)
        container.persistentStoreDescriptions = [NSPersistentStoreDescription(url: folder.appendingPathComponent("test.sqlite"))]
        container.loadPersistentStores { _, error in XCTAssertNil(error) }
        let onDisk = AppDependencies(context: container.viewContext)
        try DefaultDataSeeder(context: container.viewContext).seedIfNeeded()
        for index in 0..<20 {
            var person = TestFactory.makePerson(name: "Tracefinder \(index)")
            person.nextTouchNotes = "Tracefinder note"
            try onDisk.personRepository.save(person)
        }
        func traces() throws -> Int {
            try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).filter {
                try Data(contentsOf: $0).range(of: Data("Tracefinder".utf8)) != nil
            }.count
        }
        XCTAssertGreaterThan(try traces(), 0)

        try StoreEraser(context: container.viewContext).eraseAll()

        XCTAssertEqual(try traces(), 0)
        // The same store keeps working for whoever starts over.
        XCTAssertEqual(onDisk.cadenceRepository.fetchAll().count, 4)
        let newPerson = TestFactory.makePerson(name: "Sample Person")
        try onDisk.personRepository.save(newPerson)
        XCTAssertEqual(onDisk.personRepository.fetchAll().map(\.id), [newPerson.id])
    }

    /// SQLite reports a blocked checkpoint as a result, not an error, so it
    /// once passed for success with the names still in the log.
    func testCompact_saysSoWhenAReaderBlocksIt() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("compact-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("test.sqlite")
        var writer: OpaquePointer?
        var reader: OpaquePointer?
        defer { sqlite3_close(reader); sqlite3_close(writer) }
        XCTAssertEqual(sqlite3_open(url.path, &writer), SQLITE_OK)
        XCTAssertEqual(sqlite3_open(url.path, &reader), SQLITE_OK)
        func run(_ sql: String, on database: OpaquePointer?) {
            XCTAssertEqual(sqlite3_exec(database, sql, nil, nil, nil), SQLITE_OK, sql)
        }
        run("PRAGMA journal_mode=WAL; CREATE TABLE t(x); INSERT INTO t VALUES('Tracefinder');", on: writer)
        run("BEGIN; SELECT * FROM t;", on: reader)
        run("DELETE FROM t;", on: writer)
        func log() throws -> Data { try Data(contentsOf: URL(fileURLWithPath: url.path + "-wal")) }

        XCTAssertFalse(StoreEraser.compact(url), "a reader holds the old rows")
        XCTAssertNotNil(try log().range(of: Data("Tracefinder".utf8)))

        run("COMMIT;", on: reader)
        XCTAssertTrue(StoreEraser.compact(url))
        XCTAssertTrue(try log().isEmpty)
        XCTAssertNil(try Data(contentsOf: url).range(of: Data("Tracefinder".utf8)))
    }

    // MARK: - Failure

    func testFailedErase_changesNothing() throws {
        try fillStore()
        let people = try count("Person")
        let touches = try count("TouchEvent")
        let settings = dependencies.settingsRepository.fetch()
        let context = FailingSaveContext(concurrencyType: .mainQueueConcurrencyType)
        context.persistentStoreCoordinator = stack.container.persistentStoreCoordinator

        XCTAssertThrowsError(try StoreEraser(context: context).eraseAll())

        XCTAssertFalse(context.hasChanges, "nothing left for a later save to commit")
        XCTAssertEqual(try count("Person"), people)
        XCTAssertEqual(try count("TouchEvent"), touches)
        XCTAssertEqual(dependencies.settingsRepository.fetch(), settings)
    }
}

private final class FailingSaveContext: NSManagedObjectContext, @unchecked Sendable {
    struct SaveFailure: Error {}
    override func save() throws { throw SaveFailure() }
}
