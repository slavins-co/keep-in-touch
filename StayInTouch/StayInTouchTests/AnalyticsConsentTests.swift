//
//  AnalyticsConsentTests.swift
//  KeepInTouchTests
//
//  #570: analytics stay off until the person says yes. Onboarding asks once;
//  installs that were never asked are switched off.
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class AnalyticsConsentTests: XCTestCase {
    private var spy: SpyAnalyticsClient!
    private var settingsRepo: MockSettingsRepository!
    private var sut: OnboardingViewModel!

    override func setUp() async throws {
        try await super.setUp()
        spy = SpyAnalyticsClient()
        settingsRepo = MockSettingsRepository()
        settingsRepo.settings = AppSettingsDefaults.defaultSettings()
        makeViewModel()
        configure(allowed: true)
    }

    override func tearDown() async throws {
        AnalyticsService.resetForTesting()
        try await super.tearDown()
    }

    private func makeViewModel() {
        sut = OnboardingViewModel(
            coreDataStack: CoreDataStack.make(inMemory: true, shouldSeedDefaults: true),
            personRepository: MockPersonRepository(),
            cadenceRepository: MockCadenceRepository(),
            settingsRepository: settingsRepo
        )
    }

    private func configure(allowed: Bool?) {
        let repo = settingsRepo!
        AnalyticsService.configureForTesting(
            client: spy,
            storedEnabled: { repo.settings.map(AnalyticsService.hasConsent) },
            allowed: allowed
        )
    }

    // MARK: - Default

    func testFreshStore_startsWithAnalyticsOffAndUnanswered() {
        let stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: true)
        let settings = CoreDataAppSettingsRepository(context: stack.viewContext).fetch()

        XCTAssertEqual(settings?.analyticsEnabled, false)
        XCTAssertEqual(settings?.analyticsAnswered, false)
        XCTAssertFalse(AppSettingsDefaults.defaultSettings().analyticsEnabled)
    }

    func testStoredConsent_needsAYesThatWasGiven() {
        XCTAssertFalse(AnalyticsService.hasConsent(nil), "no settings row")
        for (enabled, answered, expected) in [(true, true, true), (true, false, false), (false, true, false)] {
            var settings = AppSettingsDefaults.defaultSettings()
            settings.analyticsEnabled = enabled
            settings.analyticsAnswered = answered
            XCTAssertEqual(AnalyticsService.hasConsent(settings), expected, "enabled \(enabled), answered \(answered)")
        }
    }

    // MARK: - Migration

    /// A database written by the version before this one, where analytics were
    /// on without asking, opened by a normal launch.
    func testLaunch_turnsAnalyticsOffForAnInstallThatWasNeverAsked() throws {
        let url = try makeStoreURL()
        let momd = try XCTUnwrap(Bundle(for: CoreDataStack.self).url(forResource: "StayInTouch", withExtension: "momd"))
        let oldModel = try XCTUnwrap(NSManagedObjectModel(contentsOf: momd.appendingPathComponent("StayInTouch_v11.mom")))
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: oldModel)
        let store = try coordinator.addPersistentStore(type: .sqlite, at: url)
        let context = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
        context.persistentStoreCoordinator = coordinator
        let row = NSManagedObject(entity: try XCTUnwrap(oldModel.entitiesByName["AppSettings"]), insertInto: context)
        row.setValuesForKeys([
            "id": AppSettings.singletonId, "theme": Theme.dark.rawValue, "breachTimeOfDay": "", "digestDay": "",
            "digestTime": "", "appVersion": "0.5.0", "onboardingCompleted": true, "analyticsEnabled": true,
            "notificationsEnabled": false, "digestEnabled": false, "demoModeEnabled": false, "dueSoonWindowDays": 3,
        ])
        try context.save()
        try coordinator.remove(store)

        let settings = try XCTUnwrap(settingsAfterLaunch(at: url))

        XCTAssertFalse(settings.analyticsEnabled)
        XCTAssertFalse(settings.analyticsAnswered)
        XCTAssertTrue(settings.onboardingCompleted, "so nobody is asked again")
        XCTAssertEqual(settings.theme, .dark, "nothing else changes")
    }

    func testLaunch_leavesAnAnswerAlone() throws {
        for enabled in [true, false] {
            let url = try makeStoreURL()
            let repo = CoreDataAppSettingsRepository(context: CoreDataStack.make(storeURL: url).viewContext)
            var settings = try XCTUnwrap(repo.fetch())
            settings.analyticsEnabled = enabled
            settings.analyticsAnswered = true
            try repo.save(settings)

            XCTAssertEqual(settingsAfterLaunch(at: url), settings)
        }
    }

    private func makeStoreURL() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder.appendingPathComponent("StayInTouch.sqlite")
    }

    private func settingsAfterLaunch(at url: URL) -> AppSettings? {
        CoreDataAppSettingsRepository(context: CoreDataStack.make(storeURL: url).viewContext).fetch()
    }

    // MARK: - The ask

    func testYes_startsAnalyticsAndIsRemembered() {
        sut.continueFromContactsRequired()
        XCTAssertEqual(sut.step, .analyticsConsent)

        sut.answerAnalytics(share: true)

        XCTAssertEqual(spy.initializeCount, 1)
        XCTAssertEqual(settingsRepo.settings?.analyticsEnabled, true)
        XCTAssertEqual(settingsRepo.settings?.analyticsAnswered, true)
        XCTAssertEqual(sut.step, .notificationsPermission)
    }

    func testYes_neverStartsAnalyticsForAMinorOrAnUnknownAge() {
        configure(allowed: nil)
        sut.answerAnalytics(share: true)
        XCTAssertEqual(spy.initializeCount, 0, "age not known yet")

        AnalyticsService.setAllowed(false)
        AnalyticsService.track("person.viewed")

        XCTAssertEqual(spy.initializeCount, 0)
        XCTAssertEqual(spy.signals, [])
    }

    func testNo_sendsNothing() {
        sut.goToContactsPermission()
        sut.continueFromContactsRequired()
        sut.answerAnalytics(share: false)
        sut.skipNotifications()

        XCTAssertEqual(spy.initializeCount, 0)
        XCTAssertEqual(spy.signals, [])
        XCTAssertEqual(settingsRepo.settings?.analyticsEnabled, false)
        XCTAssertEqual(settingsRepo.settings?.analyticsAnswered, true, "a no is an answer too")
        XCTAssertEqual(settingsRepo.settings?.onboardingCompleted, true)
    }

    /// What happened before the yes was never agreed to, so it isn't sent.
    func testYes_doesNotSendWhatCameBefore() {
        configure(allowed: nil)
        sut.goToContactsPermission()
        sut.answerAnalytics(share: true)
        AnalyticsService.setAllowed(true)

        XCTAssertEqual(spy.signals, [])
    }

    func testAsk_isShownOnce_onEveryWayToNotifications() {
        sut.continueFromContactPicker()
        XCTAssertEqual(sut.step, .analyticsConsent, "nobody picked")
        sut.answerAnalytics(share: false)

        sut.start()
        sut.continueFromContactsRequired()
        XCTAssertEqual(sut.step, .notificationsPermission, "same run")

        makeViewModel()
        sut.continueFromContactPicker()
        XCTAssertEqual(sut.step, .notificationsPermission, "onboarding started over")
    }

    func testAsk_followsAnImport_withNoWayBackToIt() async throws {
        sut.contacts = [ContactSummary(identifier: "abc123", displayName: "Alice", initials: "AL")]
        sut.selectedContactIds = ["abc123"]
        sut.continueFromContactPicker()
        sut.continueFromGroupAssignment()

        sut.continueFromLastTouchSeeding()
        for _ in 0..<50 where sut.isImporting { try await Task.sleep(for: .milliseconds(20)) }

        XCTAssertEqual(sut.rootStep, .analyticsConsent)
        XCTAssertFalse(sut.canGoBack)
    }

    /// A failed save must not leave analytics running on an answer that isn't stored.
    func testYes_thatCannotBeSaved_startsNothing() {
        settingsRepo.saveError = NSError(domain: "test", code: 1)

        sut.answerAnalytics(share: true)

        XCTAssertEqual(spy.initializeCount, 0)
        XCTAssertEqual(sut.step, .notificationsPermission, "onboarding still goes on")
    }

    // MARK: - Settings

    private func makeSettingsViewModel() -> SettingsViewModel {
        SettingsViewModel(
            coreDataStack: CoreDataStack.make(inMemory: true, shouldSeedDefaults: false),
            settingsRepository: settingsRepo,
            cadenceRepository: MockCadenceRepository(),
            groupRepository: MockGroupRepository(),
            personRepository: MockPersonRepository(),
            touchEventRepository: MockTouchEventRepository(),
            notificationCenter: MockUserNotificationCenter()
        )
    }

    func testSettingsSwitch_yesThatCannotBeSaved_startsNothing() {
        let settings = makeSettingsViewModel()
        settingsRepo.saveError = NSError(domain: "test", code: 1)

        settings.setAnalyticsEnabled(true)

        XCTAssertEqual(spy.initializeCount, 0)
        XCTAssertEqual(spy.signals, [])
    }

    func testSettingsSwitch_worksBothWaysAndCountsAsAnAnswer() {
        let settings = makeSettingsViewModel()

        settings.setAnalyticsEnabled(true)
        XCTAssertEqual(settingsRepo.settings?.analyticsEnabled, true)
        XCTAssertEqual(settingsRepo.settings?.analyticsAnswered, true)
        XCTAssertEqual(spy.initializeCount, 1)

        settings.setAnalyticsEnabled(false)
        XCTAssertEqual(settingsRepo.settings?.analyticsEnabled, false)
        XCTAssertEqual(spy.terminateCount, 1)
        XCTAssertEqual(spy.signals, ["settings.analytics.toggled"], "only the yes is sent")
    }

    // MARK: - A no stays a no

    /// Home and Contacts each hold their own copy of the settings, from before
    /// the person turned analytics off (#588).
    func testAddingSomeoneFromHome_doesNotBringBackAnOldYes() async throws {
        settingsRepo.settings?.analyticsEnabled = true
        settingsRepo.settings?.analyticsAnswered = true
        let home = makeSettingsViewModel()
        makeSettingsViewModel().setAnalyticsEnabled(false)

        await home.importSelectedContacts([ContactSummary(identifier: "cn-1", displayName: "Sample Person", initials: "SP")])

        XCTAssertEqual(settingsRepo.settings?.analyticsEnabled, false)
        AnalyticsService.relaunchForTesting()
        AnalyticsService.initialize()
        XCTAssertEqual(spy.initializeCount, 0)
    }

    func testAddingSomeoneFromHome_doesNotLoseANewYes() async throws {
        let home = makeSettingsViewModel()
        makeSettingsViewModel().setAnalyticsEnabled(true)

        await home.importSelectedContacts([ContactSummary(identifier: "cn-1", displayName: "Sample Person", initials: "SP")])

        XCTAssertEqual(settingsRepo.settings?.analyticsEnabled, true)
        XCTAssertEqual(settingsRepo.settings?.analyticsAnswered, true)
    }

    /// The phone is full: the stored settings still say yes.
    func testNo_thatCannotBeSaved_isStillANoAfterARelaunch() throws {
        settingsRepo.settings?.analyticsEnabled = true
        settingsRepo.settings?.analyticsAnswered = true
        AnalyticsService.initialize()
        XCTAssertEqual(spy.initializeCount, 1)
        settingsRepo.saveError = NSError(domain: "test", code: 1)
        makeSettingsViewModel().setAnalyticsEnabled(false)

        AnalyticsService.relaunchForTesting()
        AnalyticsService.track("app.launched")

        XCTAssertEqual(spy.initializeCount, 1, "not started again")
        XCTAssertEqual(spy.signals, [])
        XCTAssertEqual(spy.discardCount, 1)
        settingsRepo.saveError = nil
        let settings = makeSettingsViewModel()
        XCTAssertFalse(settings.settings.analyticsEnabled, "the switch shows what happens")
        settings.setTheme(.dark)
        XCTAssertEqual(settingsRepo.settings?.analyticsEnabled, false, "stored with the next save that works")
    }

    func testYes_thatCannotBeSaved_leavesTheSwitchOff() {
        settingsRepo.saveError = NSError(domain: "test", code: 1)
        let settings = makeSettingsViewModel()
        settings.setAnalyticsEnabled(true)
        XCTAssertFalse(settings.settings.analyticsEnabled)
        XCTAssertEqual(spy.initializeCount, 0)
    }

    /// The SDK keeps its history in memory for as long as the app runs, so a
    /// yes after a no waits for the next launch, which clears it first.
    func testOffThenOn_sendsNoneOfTheEarlierHistory() {
        settingsRepo.settings?.analyticsEnabled = true
        settingsRepo.settings?.analyticsAnswered = true
        AnalyticsService.initialize()
        let settings = makeSettingsViewModel()

        settings.setAnalyticsEnabled(false)
        settings.setAnalyticsEnabled(true)
        AnalyticsService.track("person.viewed")

        XCTAssertEqual(spy.terminateCount, 1)
        XCTAssertEqual(spy.initializeCount, 1, "not started again in this run")
        XCTAssertEqual(spy.signals, [])

        AnalyticsService.relaunchForTesting()
        AnalyticsService.track("app.launched")
        XCTAssertEqual(spy.discardCount, 1, "cleared before it starts")
        XCTAssertEqual(spy.initializeCount, 2)
        XCTAssertEqual(spy.signals, ["app.launched"])

        AnalyticsService.relaunchForTesting()
        AnalyticsService.initialize()
        XCTAssertEqual(spy.discardCount, 1, "once is enough")
        XCTAssertEqual(spy.initializeCount, 3)
    }

    /// The database didn't open, so setup shows again to someone who had said
    /// yes. Their new no counts at the next launch, when it opens.
    func testNo_inSetupWithoutReadableSettings_beatsTheEarlierYes() {
        var earlier = AppSettingsDefaults.defaultSettings()
        earlier.analyticsEnabled = true
        earlier.analyticsAnswered = true
        settingsRepo.settings = nil
        makeViewModel()
        AnalyticsService.initialize()

        sut.answerAnalytics(share: false)

        XCTAssertEqual(sut.step, .notificationsPermission)
        settingsRepo.settings = earlier
        AnalyticsService.relaunchForTesting()
        AnalyticsService.track("app.launched")
        XCTAssertEqual(spy.initializeCount, 0)
        XCTAssertEqual(spy.signals, [])
        XCTAssertFalse(makeSettingsViewModel().settings.analyticsEnabled, "the switch says so too")
    }

    /// A yes that couldn't be stored starts nothing, here as elsewhere, but it
    /// isn't a no either: the yes given earlier still stands.
    func testYes_inSetupWithoutReadableSettings_startsNothingAndIsNotANo() {
        var earlier = AppSettingsDefaults.defaultSettings()
        earlier.analyticsEnabled = true
        earlier.analyticsAnswered = true
        settingsRepo.settings = nil
        makeViewModel()
        AnalyticsService.initialize()

        sut.answerAnalytics(share: true)

        XCTAssertEqual(spy.initializeCount, 0)
        XCTAssertEqual(sut.step, .notificationsPermission)
        settingsRepo.settings = earlier
        AnalyticsService.relaunchForTesting()
        AnalyticsService.initialize()
        XCTAssertEqual(spy.initializeCount, 1)
        XCTAssertTrue(makeSettingsViewModel().settings.analyticsEnabled)
    }
}
