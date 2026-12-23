//
//  StoreResetTests.swift
//  KeepInTouchTests
//
//  "Reset app data", offered when the database can't be opened (#542). Runs
//  against a real file, damaged the way a broken install would be.
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class StoreResetTests: XCTestCase {
    private var directory: URL!
    private var storeURL: URL!
    private var defaults: UserDefaults!
    private let defaultsSuite = "StoreResetTests"
    private var cacheWrites: [Bool] = []

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("StoreReset-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        storeURL = directory.appendingPathComponent("StayInTouch.sqlite")
        defaults = try XCTUnwrap(UserDefaults(suiteName: defaultsSuite))
        defaults.removePersistentDomain(forName: defaultsSuite)
        cacheWrites = []
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: defaultsSuite)
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - Existing-user Pro

    func testReset_existingUser_keepsPro() throws {
        try makeExistingUser()
        try damageStore()

        let stack = launch()
        XCTAssertTrue(stack.migrationFailed, "The damaged store must fail to open")
        stack.resetStore()

        XCTAssertFalse(stack.migrationFailed)
        let settings = try XCTUnwrap(settings(in: stack))
        XCTAssertTrue(settings.isGrandfathered, "Nothing can give this Pro back once it is lost")
        XCTAssertFalse(settings.onboardingCompleted, "Everything else starts over")
    }

    func testReset_freeUser_neverGainsPro() throws {
        close(launch())
        try damageStore()

        let stack = launch()
        XCTAssertTrue(stack.migrationFailed)
        stack.resetStore()
        XCTAssertEqual(settings(in: stack)?.isGrandfathered, false)

        // Onboarding again, then a relaunch, is what an existing user looks like.
        try update(stack) { $0.onboardingCompleted = true }
        close(stack)
        XCTAssertEqual(settings(in: launch())?.isGrandfathered, false)
    }

    /// The failed launch itself clears the App Group cache, before anyone can
    /// tap Reset, so Pro has to come back from somewhere else.
    func testReset_existingUser_isProAgainWithoutARelaunch() async throws {
        try makeExistingUser()
        try damageStore()
        let stack = launch()
        let manager = PurchaseManager(
            gateway: NoPurchasesGateway(),
            settingsRepository: CoreDataAppSettingsRepository(context: stack.viewContext),
            writeCache: { self.cacheWrites.append($0) },
            reloadWidgets: {},
            grantsProForTesting: false
        )
        cacheWrites = []
        await manager.refreshEntitlements()
        XCTAssertEqual(cacheWrites, [false], "The failed launch overwrites the cache")

        stack.resetStore()
        await manager.refreshEntitlements()

        XCTAssertTrue(manager.isPro)
        XCTAssertEqual(cacheWrites.last, true)
    }

    // MARK: - The new store

    /// The widget keeps its own connection to the database.
    func testReset_whileTheWidgetHasTheStoreOpen_newStoreCanBeSaved() throws {
        try makeExistingUser()
        let widget = try openLikeTheWidget()
        defer { close(widget) }

        let stack = launch()
        try addPerson(to: stack)
        stack.resetStore()

        XCTAssertNotNil(settings(in: stack), "Seeding is the first save, and it must work")
        XCTAssertEqual(try stack.viewContext.count(for: PersonEntity.fetchRequest()), 0)
        close(stack)
        XCTAssertNotNil(settings(in: launch()), "And it must still be there after a relaunch")
    }

    /// A file SQLite can't open at all has to be removed instead of emptied.
    func testReset_unreadableFile_recovers() throws {
        close(launch())
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: storeURL.path)

        let stack = launch()
        XCTAssertTrue(stack.migrationFailed)
        stack.resetStore()

        XCTAssertFalse(stack.migrationFailed)
        XCTAssertNotNil(settings(in: stack))
    }

    // MARK: - Helpers

    private func launch() -> CoreDataStack {
        CoreDataStack.make(storeURL: storeURL) { repository in
            EntitlementBootstrap(
                settingsRepository: repository,
                grantsProForTesting: false,
                record: GrandfatherRecord(defaults: self.defaults)
            ).run { self.cacheWrites.append($0) }
        }
    }

    /// Someone who finished onboarding before Pro was paid, then opened a
    /// build that has it.
    private func makeExistingUser() throws {
        let before = CoreDataStack.make(storeURL: storeURL) { _ in }
        try update(before) { $0.onboardingCompleted = true }
        close(before)
        let after = launch()
        XCTAssertEqual(settings(in: after)?.isGrandfathered, true)
        close(after)
    }

    private func damageStore() throws {
        try Data(repeating: 0x41, count: 8192).write(to: storeURL)
    }

    private func settings(in stack: CoreDataStack) -> AppSettings? {
        CoreDataAppSettingsRepository(context: stack.viewContext).fetch()
    }

    private func update(_ stack: CoreDataStack, _ change: (inout AppSettings) -> Void) throws {
        var settings = try XCTUnwrap(settings(in: stack))
        change(&settings)
        try CoreDataAppSettingsRepository(context: stack.viewContext).save(settings)
    }

    private func addPerson(to stack: CoreDataStack) throws {
        let context = stack.viewContext
        let cadence = try XCTUnwrap(CoreDataCadenceRepository(context: context).fetchAll().first)
        try CoreDataPersonRepository(context: context).save(Person(
            identity: Person.Identity(id: UUID(), displayName: "Old Person", initials: "OP", avatarColor: "#FF6B6B"),
            cadenceId: cadence.id,
            groupIds: [],
            isPaused: false,
            isTracked: true,
            touchState: Person.TouchState(lastTouchAt: nil, snoozedUntil: nil, cadenceAddedAt: nil),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: Date(), modifiedAt: Date(), sortOrder: 0)
        ))
    }

    private func close(_ stack: CoreDataStack) {
        close(stack.container)
    }

    private func close(_ container: NSPersistentContainer) {
        container.viewContext.reset()
        for store in container.persistentStoreCoordinator.persistentStores {
            try? container.persistentStoreCoordinator.remove(store)
        }
    }

    private func openLikeTheWidget() throws -> NSPersistentContainer {
        let container = NSPersistentContainer(name: "StayInTouch")
        container.persistentStoreDescriptions.first?.url = storeURL
        var loadError: Error?
        container.loadPersistentStores { loadError = $1 }
        XCTAssertNil(loadError)
        _ = try container.viewContext.count(for: AppSettingsEntity.fetchRequest())
        return container
    }

    private struct NoPurchasesGateway: StoreKitGateway {
        func loadProducts(ids: [String]) async throws -> [ProProduct] { [] }
        func ownedProductIDs() async -> Set<String> { [] }
        func purchase(productID: String) async throws -> PurchaseOutcome { .cancelled }
        func sync() async throws {}
        func transactionUpdates() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
    }
}
