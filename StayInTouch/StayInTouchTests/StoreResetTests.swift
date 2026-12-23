//
//  StoreResetTests.swift
//  KeepInTouchTests
//
//  "Reset app data", offered when the database can't be opened (#542). Runs
//  against a real file, damaged the way a broken install would be.
//

import Combine
import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class StoreResetTests: XCTestCase {
    private var directory: URL!
    private var storeURL: URL!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("StoreReset-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        storeURL = directory.appendingPathComponent("StayInTouch.sqlite")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testReset_damagedFile_recovers() throws {
        close(CoreDataStack.make(storeURL: storeURL))
        try Data(repeating: 0x41, count: 8192).write(to: storeURL)

        try assertResetRecovers()
    }

    /// A file SQLite can't open at all has to be removed instead of emptied.
    func testReset_unreadableFile_recovers() throws {
        close(CoreDataStack.make(storeURL: storeURL))
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: storeURL.path)

        try assertResetRecovers()
    }

    /// The widget keeps its own connection to the database.
    func testReset_whileTheWidgetHasTheStoreOpen_newStoreCanBeSaved() throws {
        let stack = CoreDataStack.make(storeURL: storeURL)
        try addPerson(to: stack)
        let widget = try openLikeTheWidget()
        defer { close(widget) }

        stack.resetStore()

        XCTAssertNotNil(settings(in: stack), "Seeding is the first save, and it must work")
        XCTAssertEqual(try stack.viewContext.count(for: PersonEntity.fetchRequest()), 0)
        close(stack)
        let relaunched = CoreDataStack.make(storeURL: storeURL)
        XCTAssertNotNil(settings(in: relaunched), "And it must still be there after a relaunch")
        close(relaunched)
    }

    /// Onboarding reads the settings once, when it is created. The one on
    /// screen was created while the database couldn't be opened (#544).
    func testReset_onboardingCanFinishWithoutARelaunch() throws {
        try Data(repeating: 0x41, count: 8192).write(to: storeURL)
        let stack = CoreDataStack.make(storeURL: storeURL)
        XCTAssertTrue(stack.migrationFailed)
        var onboarding = OnboardingViewModel(coreDataStack: stack)
        // What the app's root view does when this arrives.
        let rebuild = NotificationCenter.default.publisher(for: .dataDidErase).sink { _ in
            onboarding = OnboardingViewModel(coreDataStack: stack)
        }
        defer { rebuild.cancel() }

        stack.resetStore()
        onboarding.skipNotifications()

        XCTAssertEqual(settings(in: stack)?.onboardingCompleted, true)
        close(stack)
    }

    // MARK: - Helpers

    private func assertResetRecovers(line: UInt = #line) throws {
        let stack = CoreDataStack.make(storeURL: storeURL)
        XCTAssertTrue(stack.migrationFailed, "The file must fail to open first", line: line)
        XCTAssertTrue(stack.canReset, "A broken file is what a reset is for", line: line)

        stack.resetStore()

        XCTAssertFalse(stack.migrationFailed, line: line)
        XCTAssertNotNil(settings(in: stack), line: line)
        close(stack)
    }

    private func settings(in stack: CoreDataStack) -> AppSettings? {
        CoreDataAppSettingsRepository(context: stack.viewContext).fetch()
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

    private func openLikeTheWidget() throws -> NSPersistentContainer {
        let container = NSPersistentContainer(name: "StayInTouch")
        container.persistentStoreDescriptions.first?.url = storeURL
        var loadError: Error?
        container.loadPersistentStores { loadError = $1 }
        XCTAssertNil(loadError)
        XCTAssertEqual(try container.viewContext.count(for: PersonEntity.fetchRequest()), 1)
        return container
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
}
