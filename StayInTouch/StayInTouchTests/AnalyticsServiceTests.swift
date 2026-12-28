//
//  AnalyticsServiceTests.swift
//  StayInTouchTests
//
//  Locks in the analytics opt-out contract (#398): with analytics off the
//  SDK is never initialized, toggling off terminates it, toggling on starts it.
//

import XCTest
@testable import StayInTouch

final class SpyAnalyticsClient: AnalyticsClient, @unchecked Sendable {
    let minimumRunTimeBeforeTerminate: TimeInterval
    private let lock = NSLock()
    private var _initializeCount = 0
    private var _terminateCount = 0
    private var _discardCount = 0
    private var _signals: [String] = []
    private var _parameters: [[String: String]] = []

    init(minimumRunTimeBeforeTerminate: TimeInterval = 0) {
        self.minimumRunTimeBeforeTerminate = minimumRunTimeBeforeTerminate
    }

    var initializeCount: Int { lock.withLock { _initializeCount } }
    var terminateCount: Int { lock.withLock { _terminateCount } }
    var discardCount: Int { lock.withLock { _discardCount } }
    var signals: [String] { lock.withLock { _signals } }
    var parameters: [[String: String]] { lock.withLock { _parameters } }

    func initialize(appID: String) { lock.withLock { _initializeCount += 1 } }
    func terminate() { lock.withLock { _terminateCount += 1 } }
    func discardStoredData() { lock.withLock { _discardCount += 1 } }
    func signal(_ name: String, parameters: [String: String]) {
        lock.withLock {
            _signals.append(name)
            _parameters.append(parameters)
        }
    }
}

final class AnalyticsServiceTests: XCTestCase {
    private var spy: SpyAnalyticsClient!

    override func setUp() {
        super.setUp()
        spy = SpyAnalyticsClient()
    }

    override func tearDown() {
        AnalyticsService.resetForTesting()
        super.tearDown()
    }

    private func configure(storedEnabled: Bool, allowed: Bool? = true) {
        AnalyticsService.configureForTesting(client: spy, storedEnabled: { storedEnabled }, allowed: allowed)
    }

    // MARK: - Age signal (#554)

    func test_whilePending_noEntryPointStartsTheSDKOrSends() {
        configure(storedEnabled: true, allowed: nil)
        AnalyticsService.initialize()
        AnalyticsService.track("app.launched")
        AnalyticsService.updateEnabled(true)
        XCTAssertEqual(spy.initializeCount, 0)
        XCTAssertEqual(spy.signals, [])
    }

    func test_allowed_sendsWaitingSignalsInOrder_unchanged() {
        configure(storedEnabled: true, allowed: nil)
        AnalyticsService.track("app.launched")
        AnalyticsService.track("search.used", parameters: ["a": "b"])
        AnalyticsService.setAllowed(true)
        AnalyticsService.track("person.viewed")
        XCTAssertEqual(spy.initializeCount, 1)
        XCTAssertEqual(spy.signals, ["app.launched", "search.used", "person.viewed"])
        XCTAssertEqual(spy.parameters, [[:], ["a": "b"], [:]], "No signal gains age data")
    }

    func test_waitingSignals_areBounded_oldestDroppedFirst() {
        configure(storedEnabled: true, allowed: nil)
        for index in 0..<60 { AnalyticsService.track("signal.\(index)") }
        AnalyticsService.setAllowed(true)
        XCTAssertEqual(spy.signals, (10..<60).map { "signal.\($0)" })
    }

    func test_notAllowed_dropsWaitingSignals_andNothingStartsTheSDK() {
        configure(storedEnabled: true, allowed: nil)
        AnalyticsService.track("app.launched")
        AnalyticsService.setAllowed(false)
        AnalyticsService.initialize()
        AnalyticsService.track("person.viewed")
        AnalyticsService.updateEnabled(false)
        AnalyticsService.updateEnabled(true)
        AnalyticsService.track("person.viewed")
        XCTAssertEqual(spy.initializeCount, 0)
        XCTAssertEqual(spy.signals, [])
    }

    func test_optOut_stillAppliesWhenAllowed() {
        configure(storedEnabled: false, allowed: nil)
        AnalyticsService.track("app.launched")
        AnalyticsService.setAllowed(true)
        XCTAssertEqual(spy.initializeCount, 0)
        AnalyticsService.updateEnabled(true)
        XCTAssertEqual(spy.signals, [], "Signals from while it was off are never sent")
    }

    func test_optOutWhilePending_dropsWaitingSignals() {
        configure(storedEnabled: true, allowed: nil)
        AnalyticsService.track("app.launched")
        AnalyticsService.updateEnabled(false)
        AnalyticsService.updateEnabled(true)
        AnalyticsService.setAllowed(true)
        XCTAssertEqual(spy.signals, [])
    }

    // MARK: - Signals left on disk (#570)

    func test_launchWhileOff_discardsSignalsLeftByAnEarlierLaunch() {
        configure(storedEnabled: false)
        AnalyticsService.initialize()
        XCTAssertEqual(spy.discardCount, 1, "a later yes must not send them")
        AnalyticsService.updateEnabled(true)
        XCTAssertEqual(spy.initializeCount, 1)
    }

    /// The real store survives a launch; the tests above use one in memory.
    func test_choiceStore_isKeptInDefaults() {
        let store = AnalyticsChoiceStore.standard
        let before = store.get()
        defer { store.set(before) }
        store.set(.no)
        XCTAssertEqual(AnalyticsChoiceStore.standard.get(), .no)
        store.set(nil)
        XCTAssertNil(AnalyticsChoiceStore.standard.get())
    }

    func test_launchWhileOn_keepsSignalsLeftByAnEarlierLaunch() {
        configure(storedEnabled: true)
        AnalyticsService.initialize()
        XCTAssertEqual(spy.discardCount, 0)
    }

    func test_liveClient_deletesTheSDKsSavedSignalsAndHistory() throws {
        let url = TelemetryDeckClient.unsentSignalsURL
        try Data("[]".utf8).write(to: url)
        XCTAssertEqual(TelemetryDeckClient.historySuiteName, "com.telemetrydeck.a653b5691cfc", "the SDK's name for this app")
        let history = try XCTUnwrap(UserDefaults(suiteName: TelemetryDeckClient.historySuiteName))
        history.set("2026-01-01", forKey: "firstSessionDate")
        TelemetryDeckClient().discardStoredData()
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertNil(history.string(forKey: "firstSessionDate"), "sent with every signal after a later yes")
    }

    // MARK: - Opt-out (#398)

    func test_uiTestingLaunch_neverStartsSDKOrSends() {
        AnalyticsService.configureForTesting(
            client: spy,
            storedEnabled: { true },
            allowed: true,
            launchArguments: ["App", CoreDataStack.uiTestingArgument]
        )
        AnalyticsService.initialize()
        AnalyticsService.track("app.launched")
        AnalyticsService.updateEnabled(true)
        XCTAssertEqual(spy.initializeCount, 0, "UI-test runs must not start TelemetryDeck (#478)")
        XCTAssertEqual(spy.signals, [])
    }

    func test_initialize_whenStoredSettingOff_neverInitializesSDK() {
        configure(storedEnabled: false)
        AnalyticsService.initialize()
        XCTAssertEqual(spy.initializeCount, 0)
    }

    func test_initialize_whenStoredSettingOn_initializesSDKOnce() {
        configure(storedEnabled: true)
        AnalyticsService.initialize()
        AnalyticsService.initialize()
        XCTAssertEqual(spy.initializeCount, 1)
    }

    func test_track_whenOff_isNoOpAndNeverInitializes() {
        configure(storedEnabled: false)
        AnalyticsService.track("app.launched")
        XCTAssertEqual(spy.initializeCount, 0)
        XCTAssertTrue(spy.signals.isEmpty)
    }

    func test_track_whenOn_sendsSignal() {
        configure(storedEnabled: true)
        AnalyticsService.track("app.launched")
        XCTAssertEqual(spy.signals, ["app.launched"])
    }

    func test_updateEnabledFalse_terminatesSDKAndStopsSignals() {
        configure(storedEnabled: true)
        AnalyticsService.initialize()
        AnalyticsService.updateEnabled(false)
        XCTAssertEqual(spy.terminateCount, 1)
        AnalyticsService.track("person.viewed")
        XCTAssertTrue(spy.signals.isEmpty)
    }

    func test_updateEnabledFalse_whenNeverInitialized_doesNotTerminate() {
        configure(storedEnabled: false)
        AnalyticsService.initialize()
        AnalyticsService.updateEnabled(false)
        XCTAssertEqual(spy.terminateCount, 0)
    }

    func test_updateEnabledTrue_afterOffLaunch_initializesSDKAndSignals() {
        configure(storedEnabled: false)
        AnalyticsService.initialize()
        AnalyticsService.updateEnabled(true)
        XCTAssertEqual(spy.initializeCount, 1)
        AnalyticsService.track("settings.analytics.toggled")
        XCTAssertEqual(spy.signals, ["settings.analytics.toggled"])
    }

    /// The settings can't be read, a full disk during an update for example:
    /// off for this launch, but the history of someone who said yes stays.
    func test_unreadableSettings_stayOffAndDiscardNothing() {
        AnalyticsService.configureForTesting(client: spy, storedEnabled: { nil }, allowed: true)
        AnalyticsService.track("app.launched")
        XCTAssertEqual(spy.initializeCount, 0)
        XCTAssertEqual(spy.signals, [])
        XCTAssertEqual(spy.discardCount, 0)
    }

    func test_yesAfterUnreadableSettings_sendsNothingSavedBefore() {
        AnalyticsService.configureForTesting(client: spy, storedEnabled: { nil }, allowed: true)
        AnalyticsService.initialize()
        AnalyticsService.updateEnabled(true)
        XCTAssertEqual(spy.discardCount, 1)
        XCTAssertEqual(spy.initializeCount, 1)
    }

    func test_updateEnabledTrue_whenAlreadyRunning_doesNotReinitialize() {
        configure(storedEnabled: true)
        AnalyticsService.initialize()
        AnalyticsService.updateEnabled(true)
        XCTAssertEqual(spy.initializeCount, 1)
    }

    func test_updateEnabledFalse_insideStartupWindow_defersTerminateAndBlocksSignals() {
        let slowSpy = SpyAnalyticsClient(minimumRunTimeBeforeTerminate: 0.2)
        AnalyticsService.configureForTesting(client: slowSpy, storedEnabled: { true }, allowed: true)
        AnalyticsService.initialize()
        AnalyticsService.updateEnabled(false)
        XCTAssertEqual(slowSpy.terminateCount, 0, "terminate must wait out the SDK startup window")
        AnalyticsService.track("person.viewed")
        XCTAssertTrue(slowSpy.signals.isEmpty)

        let terminated = expectation(description: "deferred terminate runs")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertEqual(slowSpy.terminateCount, 1)
            terminated.fulfill()
        }
        wait(for: [terminated], timeout: 2)
    }

    func test_toggleOffThenOn_insideStartupWindow_stillStopsForThisRun() {
        let slowSpy = SpyAnalyticsClient(minimumRunTimeBeforeTerminate: 0.2)
        AnalyticsService.configureForTesting(client: slowSpy, storedEnabled: { true }, allowed: true)
        AnalyticsService.initialize()
        AnalyticsService.updateEnabled(false)
        AnalyticsService.updateEnabled(true)

        let settled = expectation(description: "deferred terminate window passes")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertEqual(slowSpy.terminateCount, 1)
            XCTAssertEqual(slowSpy.initializeCount, 1)
            settled.fulfill()
        }
        wait(for: [settled], timeout: 2)
        AnalyticsService.track("app.foregrounded")
        XCTAssertEqual(slowSpy.signals, [])
    }
}
