//
//  EraseAllDataUseCaseTests.swift
//  KeepInTouchTests
//
//  "Erase all data" outside the store (#536): preferences, App Group files,
//  exports, notifications and memory.
//

import UserNotifications
import XCTest
@testable import StayInTouch

@MainActor
final class EraseAllDataUseCaseTests: XCTestCase {
    private struct EraseFailure: Error {}

    private final class Recorder: NotificationRescheduling {
        var steps: [String] = []
        var onReschedule: () -> Void = {}
        func rescheduleAll() async { steps.append("reschedule"); onReschedule() }
    }

    private var folder: URL!
    private var suites: [String] = []
    private var defaults: UserDefaults!
    private var sharedDefaults: UserDefaults!
    private var center: MockUserNotificationCenter!
    private var recorder: Recorder!

    override func setUp() async throws {
        try await super.setUp()
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("erase-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: folder.appendingPathComponent("tmp"), withIntermediateDirectories: true
        )
        suites = ["erase-app-\(UUID().uuidString)", "erase-group-\(UUID().uuidString)"]
        defaults = UserDefaults(suiteName: suites[0])
        sharedDefaults = UserDefaults(suiteName: suites[1])
        center = MockUserNotificationCenter()
        recorder = Recorder()
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        suites.forEach { UserDefaults.standard.removePersistentDomain(forName: $0) }
        try await super.tearDown()
    }

    private func file(_ name: String) -> URL { folder.appendingPathComponent(name) }

    private func exists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: file(name).path)
    }

    private func makeSUT(eraseStore: @escaping () throws -> Void = {}) -> EraseAllDataUseCase {
        let recorder = recorder!
        return EraseAllDataUseCase(
            waitForWrites: { recorder.steps.append("wait") },
            eraseStore: { recorder.steps.append("store"); try eraseStore() },
            notificationCenter: center,
            rescheduler: recorder,
            defaults: defaults,
            sharedDefaults: sharedDefaults,
            birthdayCacheURL: file("birthdayCache.json"),
            temporaryDirectory: file("tmp"),
            legacyStoreURL: file("old.sqlite"),
            clearMemory: { recorder.steps.append("memory") },
            reloadWidgets: { recorder.steps.append("widgets") },
            resetNavigation: { recorder.steps.append("navigation") }
        )
    }

    /// Everything an erase finds outside the store, with the files that stay.
    private func fill() throws {
        RecentGroupsStore(defaults: defaults).append(personIds: [UUID(), UUID()])
        var prompt = FreshStartPromptStore(defaults: defaults)
        prompt.recordAppOpen()
        prompt.recordDismissal()
        AvatarStyleStore(defaults: sharedDefaults).style = .circle
        NicknameDisplayStore(defaults: sharedDefaults).showsNicknames = false
        for name in ["birthdayCache.json", "entitlementCache.json", ".StayInTouch-migration-complete",
                     "tmp/keepintouch-export-1.json", "tmp/keepintouch-history-1.csv",
                     "old.sqlite", "old.sqlite-wal", "old.sqlite-shm"] {
            try Data("x".utf8).write(to: file(name))
        }
        defaults.set(true, forKey: "hasMigratedToAppGroup")
    }

    func testErase_clearsPreferences() async throws {
        try fill()
        let tips = TipsDatastore.epoch(in: defaults)

        try await makeSUT().execute()

        XCTAssertTrue(RecentGroupsStore(defaults: defaults).load().isEmpty)
        XCTAssertNil(FreshStartPromptStore(defaults: defaults).lastAppOpenedAt)
        XCTAssertNil(FreshStartPromptStore(defaults: defaults).lastDismissedAt)
        XCTAssertEqual(AvatarStyleStore(defaults: sharedDefaults).style, .stamp)
        XCTAssertTrue(NicknameDisplayStore(defaults: sharedDefaults).showsNicknames)
        XCTAssertEqual(TipsDatastore.epoch(in: defaults), tips + 1, "tips start over next launch")
    }

    func testErase_removesFilesThatHoldPeople() async throws {
        try fill()

        try await makeSUT().execute()

        XCTAssertFalse(exists("birthdayCache.json"))
        XCTAssertFalse(exists("tmp/keepintouch-export-1.json"))
        XCTAssertFalse(exists("tmp/keepintouch-history-1.csv"))
        XCTAssertFalse(exists("old.sqlite"))
        XCTAssertFalse(exists("old.sqlite-wal"))
        XCTAssertFalse(exists("old.sqlite-shm"))
    }

    func testErase_keepsProAndTheMigrationGuards() async throws {
        try fill()

        try await makeSUT().execute()

        XCTAssertTrue(exists("entitlementCache.json"), "widgets read Pro here")
        XCTAssertTrue(exists(".StayInTouch-migration-complete"), "an old store must not be copied back in")
        XCTAssertTrue(defaults.bool(forKey: "hasMigratedToAppGroup"))
    }

    func testErase_reschedulesThenRemovesDeliveredNotifications() async throws {
        let center = center!
        var removedBeforeReschedule = 0
        recorder.onReschedule = { removedBeforeReschedule = center.removeAllDeliveredCallCount }

        try await makeSUT().execute()

        // A reminder can still fire until the queue is empty.
        XCTAssertEqual(removedBeforeReschedule, 0)
        XCTAssertEqual(center.removeAllDeliveredCallCount, 1)
        // Navigation last: switching tabs while the old screens are still up
        // would open Home on the people just erased.
        XCTAssertEqual(recorder.steps, ["wait", "store", "memory", "widgets", "reschedule", "navigation"])
    }

    /// The real scheduler over an erased store: nothing pending, badge 0.
    func testErase_leavesNothingScheduledAndNoBadge() async throws {
        let stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: false)
        let dependencies = AppDependencies(context: stack.viewContext)
        try DefaultDataSeeder(context: stack.viewContext).seedIfNeeded()
        let cadence = try XCTUnwrap(dependencies.cadenceRepository.fetchAll().first)
        try dependencies.personRepository.save(TestFactory.makePerson(
            name: "Sample Person", cadenceId: cadence.id, lastTouchAt: Date(timeIntervalSinceNow: -400 * 86_400)
        ))
        var settings = try XCTUnwrap(dependencies.settingsRepository.fetch())
        settings.notificationsEnabled = true
        try dependencies.settingsRepository.save(settings)
        let scheduler = NotificationScheduler(
            settingsRepository: dependencies.settingsRepository,
            personRepository: dependencies.personRepository,
            cadenceRepository: dependencies.cadenceRepository,
            notificationCenter: center
        )
        await scheduler.scheduleAll()
        XCTAssertFalse(center.addedRequests.isEmpty)
        XCTAssertEqual(center.badgeCounts.last, 1)

        var sut = makeSUT(eraseStore: { try StoreEraser(context: stack.viewContext).eraseAll() })
        sut.rescheduler = scheduler
        try await sut.execute()

        XCTAssertTrue(center.addedRequests.isEmpty)
        XCTAssertEqual(center.badgeCounts.last, 0)
    }

    /// An import started on another screen is still saving when the user
    /// erases. Its people must be erased too, not saved into the empty store.
    func testErase_waitsForAnImportStillSaving() async throws {
        let stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: false)
        let people = CoreDataPersonRepository(context: stack.viewContext)
        try DefaultDataSeeder(context: stack.viewContext).seedIfNeeded()
        let activity = StoreWriteActivity()
        activity.begin()
        var sut = makeSUT(eraseStore: { try StoreEraser(context: stack.viewContext).eraseAll() })
        sut.waitForWrites = { await activity.waitUntilIdle() }

        let erase = Task { try await sut.execute() }
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertFalse(recorder.steps.contains("store"), "erased while the import was saving")
        try people.save(TestFactory.makePerson(name: "Sample Person"))
        activity.end()
        try await erase.value

        XCTAssertTrue(people.fetchAll().isEmpty)
    }

    func testWriteActivity_waitsForEveryWrite() async {
        let activity = StoreWriteActivity()
        await activity.waitUntilIdle() // nothing running: returns at once
        activity.begin()
        activity.begin()
        var isIdle = false
        let wait = Task { await activity.waitUntilIdle(); isIdle = true }

        activity.end()
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertFalse(isIdle, "one is still running")

        activity.end()
        await wait.value
        XCTAssertTrue(isIdle)
    }

    func testErase_tellsTheAppToStartOver() async throws {
        let posted = expectation(forNotification: .dataDidErase, object: nil)

        try await makeSUT().execute()

        await fulfillment(of: [posted], timeout: 1)
    }

    func testFailedStoreErase_touchesNothingElse() async throws {
        try fill()
        let posted = expectation(forNotification: .dataDidErase, object: nil)
        posted.isInverted = true

        do {
            try await makeSUT(eraseStore: { throw EraseFailure() }).execute()
            XCTFail("expected the store failure to surface")
        } catch is EraseFailure {}

        XCTAssertEqual(recorder.steps, ["wait", "store"])
        XCTAssertEqual(center.removeAllDeliveredCallCount, 0)
        XCTAssertTrue(exists("birthdayCache.json"))
        XCTAssertTrue(exists("tmp/keepintouch-export-1.json"))
        XCTAssertEqual(AvatarStyleStore(defaults: sharedDefaults).style, .circle)
        XCTAssertFalse(RecentGroupsStore(defaults: defaults).load().isEmpty)
        await fulfillment(of: [posted], timeout: 0.1)
    }
}
