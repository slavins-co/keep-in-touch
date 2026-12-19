//
//  WalkthroughCoordinatorTests.swift
//  KeepInTouchTests
//
//  Unit tests for the tutorial walkthrough state machine.
//

import XCTest
@testable import StayInTouch

@MainActor
final class WalkthroughCoordinatorTests: XCTestCase {
    private var settingsRepo: MockSettingsRepository!
    private var coordinator: WalkthroughCoordinator!

    override func setUp() async throws {
        try await super.setUp()
        settingsRepo = MockSettingsRepository()
        settingsRepo.settings = MockSettingsRepository.makeSettings()
        coordinator = WalkthroughCoordinator(
            settingsRepository: settingsRepo,
            hapticsEnabled: false
        )
    }

    // MARK: - start

    func test_start_setsWelcomeAndClearsHistory() {
        coordinator.start()
        XCTAssertEqual(coordinator.currentStep, .welcome)
        XCTAssertTrue(coordinator.stepHistory.isEmpty)
        XCTAssertFalse(coordinator.isPresentingDemoDetail)
        XCTAssertFalse(coordinator.didComplete)
    }

    // MARK: - advance

    func test_advance_walksThroughAllStepsInOrder() {
        coordinator.start()
        let expected: [WalkthroughStep] = [
            .welcome, .homeOverdue, .homeDueSoon, .homeAllGood,
            .homeFilters, .homeSearch,
            .detailHero, .detailQuickActions, .detailLogTouch,
            .detailNextTouchNotes, .detailTimeline,
            .detailEdit, .detailWrap,
        ]
        for step in expected {
            XCTAssertEqual(coordinator.currentStep, step)
            coordinator.advance()
        }
        XCTAssertNil(coordinator.currentStep)
        XCTAssertTrue(coordinator.didComplete)
    }

    /// The person page's settings live behind the toolbar's Edit button
    /// (#435). A toolbar item can't be spotlighted reliably (#382), so the
    /// Edit step is a centered card, never skipped for a missing anchor.
    func test_detailEdit_isACenteredCardTeachingEdit() {
        XCTAssertTrue(WalkthroughStep.detailEdit.isCentered)
        XCTAssertNil(WalkthroughStep.detailEdit.anchorID)
        XCTAssertEqual(WalkthroughStep.detailEdit.phase, .detailB)
    }

    func test_advance_acrossAtoBBoundary_setsIsPresentingDemoDetail() {
        coordinator.start()
        // welcome → homeOverdue → homeDueSoon → homeAllGood → homeFilters → homeSearch
        for _ in 0..<5 { coordinator.advance() }
        XCTAssertEqual(coordinator.currentStep, .homeSearch)
        XCTAssertFalse(coordinator.isPresentingDemoDetail)
        coordinator.advance()
        XCTAssertEqual(coordinator.currentStep, .detailHero)
        XCTAssertTrue(coordinator.isPresentingDemoDetail)
    }

    func test_advance_skipsStepsForEmptySections() {
        coordinator.start()
        // Only the Later section has people.
        coordinator.updateAvailableAnchors([TutorialAnchor.sectionAllGood])
        coordinator.advance()
        XCTAssertEqual(coordinator.currentStep, .homeAllGood)
        coordinator.advance()
        XCTAssertEqual(coordinator.currentStep, .homeFilters, "A centered card, so never skipped")
        coordinator.back()
        XCTAssertEqual(coordinator.currentStep, .homeAllGood)
        coordinator.back()
        XCTAssertEqual(coordinator.currentStep, .welcome)
    }

    func test_advance_withNoHomeSections_keepsOnlyCenteredHomeSteps() {
        coordinator.start()
        coordinator.updateAvailableAnchors([])
        coordinator.advance()
        XCTAssertEqual(coordinator.currentStep, .homeFilters, "The filter card needs no section")
        coordinator.advance()
        XCTAssertEqual(coordinator.currentStep, .homeSearch)
        coordinator.advance()
        XCTAssertEqual(coordinator.currentStep, .detailHero)
        XCTAssertTrue(coordinator.isPresentingDemoDetail)
    }

    func test_advance_atFinalStep_marksComplete_persistsFlag() async {
        coordinator.start()
        // Advance to .detailWrap, the last step.
        for _ in 0..<(WalkthroughCoordinator.stepOrder.count - 1) { coordinator.advance() }
        XCTAssertEqual(coordinator.currentStep, .detailWrap)
        XCTAssertEqual(settingsRepo.saveCount, 0)
        coordinator.advance()
        XCTAssertNil(coordinator.currentStep)
        XCTAssertTrue(coordinator.didComplete)
        XCTAssertEqual(settingsRepo.saveCount, 1)
        XCTAssertTrue(settingsRepo.settings?.tutorialCompleted ?? false)
        XCTAssertEqual(settingsRepo.settings?.tutorialVersion, WalkthroughCoordinator.currentVersion)
        // The demo detail stays visible briefly after wrap before dismissing.
        // Yield once so the held-dismiss Task can be observed if needed.
        await Task.yield()
    }

    // MARK: - back

    func test_back_popsHistoryAndRestoresStep() {
        coordinator.start()
        coordinator.advance()
        coordinator.advance()
        XCTAssertEqual(coordinator.currentStep, .homeDueSoon)
        coordinator.back()
        XCTAssertEqual(coordinator.currentStep, .homeOverdue)
    }

    func test_back_atFirstStep_isNoOp() {
        coordinator.start()
        coordinator.back()
        XCTAssertEqual(coordinator.currentStep, .welcome)
    }

    func test_back_acrossBtoABoundary_dismissesDemoDetail() {
        coordinator.start()
        // welcome → homeOverdue → homeDueSoon → homeAllGood → homeFilters → homeSearch → detailHero
        for _ in 0..<6 { coordinator.advance() }
        XCTAssertEqual(coordinator.currentStep, .detailHero)
        XCTAssertTrue(coordinator.isPresentingDemoDetail)
        coordinator.back()
        XCTAssertEqual(coordinator.currentStep, .homeSearch)
        XCTAssertFalse(coordinator.isPresentingDemoDetail)
    }

    // MARK: - skip

    func test_skip_fromAnyStep_marksCompleteAndPersists() {
        coordinator.start()
        coordinator.advance()
        coordinator.advance()
        coordinator.skip()
        XCTAssertNil(coordinator.currentStep)
        XCTAssertTrue(coordinator.didComplete)
        XCTAssertEqual(settingsRepo.saveCount, 1)
        XCTAssertTrue(settingsRepo.settings?.tutorialCompleted ?? false)
    }

    func test_skip_fromDetailPhase_clearsIsPresentingDemoDetail() {
        coordinator.start()
        for _ in 0..<6 { coordinator.advance() }
        XCTAssertEqual(coordinator.currentStep, .detailHero)
        XCTAssertTrue(coordinator.isPresentingDemoDetail)
        coordinator.skip()
        XCTAssertFalse(coordinator.isPresentingDemoDetail)
        XCTAssertTrue(coordinator.didComplete)
    }

    /// Re-entrant `markComplete` (e.g. user swipes the demo cover down during
    /// the 2s wrap-CTA hold) must be idempotent — exactly one save, one tip
    /// gate update, regardless of how many times skip/advance fires after the
    /// initial completion.
    func test_markComplete_isIdempotent_underReentry() {
        coordinator.start()
        for _ in 0..<(WalkthroughCoordinator.stepOrder.count - 1) { coordinator.advance() }
        XCTAssertEqual(coordinator.currentStep, .detailWrap)
        XCTAssertEqual(settingsRepo.saveCount, 0)

        coordinator.advance() // first completion
        XCTAssertTrue(coordinator.didComplete)
        XCTAssertEqual(settingsRepo.saveCount, 1)

        // Simulated re-entry: user swipe-dismisses the cover during the hold,
        // which routes through WalkthroughHost binding → skip() → markComplete.
        coordinator.skip()
        coordinator.skip()

        XCTAssertEqual(settingsRepo.saveCount, 1, "markComplete must be idempotent")
    }

    // MARK: - phase helpers

    func test_isInDetailPhase_reflectsCurrentStep() {
        coordinator.start()
        XCTAssertFalse(coordinator.isInDetailPhase)
        for _ in 0..<6 { coordinator.advance() }
        XCTAssertEqual(coordinator.currentStep, .detailHero)
        XCTAssertTrue(coordinator.isInDetailPhase)
    }

    func test_canGoBack_reflectsStepHistory() {
        coordinator.start()
        XCTAssertFalse(coordinator.canGoBack)
        coordinator.advance()
        XCTAssertTrue(coordinator.canGoBack)
    }
}

// MARK: - Auto-start suppression (#402)

@MainActor
final class WalkthroughAutoStartTests: XCTestCase {
    private var repo: MockSettingsRepository!

    override func setUp() async throws {
        try await super.setUp()
        repo = MockSettingsRepository()
        repo.settings = MockSettingsRepository.makeSettings()
    }

    func test_freshInstall_onboardingDone_isStampedCompleted() {
        XCTAssertFalse(repo.settings?.tutorialCompleted ?? true)
        XCTAssertNil(repo.settings?.tutorialVersion)

        let result = WalkthroughAutoStart.suppress(repository: repo)

        XCTAssertEqual(result?.tutorialCompleted, true, "ContentView mounts WalkthroughHost only while this is false")
        XCTAssertEqual(result?.tutorialVersion, WalkthroughCoordinator.currentVersion)
        XCTAssertEqual(repo.settings?.tutorialCompleted, true)
        XCTAssertEqual(repo.settings?.tutorialVersion, WalkthroughCoordinator.currentVersion)
    }

    func test_saveFailure_stillReturnsStampedSettings() {
        final class FailingRepo: AppSettingsRepository, @unchecked Sendable {
            struct Boom: Error {}
            var settings: AppSettings?
            func fetch() -> AppSettings? { settings }
            func save(_ settings: AppSettings) throws { throw Boom() }
        }
        let failing = FailingRepo()
        failing.settings = MockSettingsRepository.makeSettings()

        let result = WalkthroughAutoStart.suppress(repository: failing)

        XCTAssertEqual(result?.tutorialCompleted, true, "A failed stamp must not let the tour auto-start")
        XCTAssertEqual(result?.tutorialVersion, WalkthroughCoordinator.currentVersion)
    }

    func test_logCatchUpTip_gating() {
        func eligible(banner: Bool = false, select: Bool = false, row: Bool = true) -> Bool {
            LogCatchUpTip.isTipEligible(showsAllCaughtUpBanner: banner, isSelectMode: select, hasVisibleRow: row)
        }
        XCTAssertTrue(eligible())
        XCTAssertFalse(eligible(banner: true))
        XCTAssertFalse(eligible(select: true))
        XCTAssertFalse(eligible(row: false), "An empty or fully collapsed list has nothing to point at")
    }

    func test_replay_withoutStampedVersion_isNotRestamped() {
        // A failed stamp save leaves tutorialVersion nil.
        repo.settings?.tutorialCompleted = true
        let settingsViewModel = SettingsViewModel(
            settingsRepository: repo,
            cadenceRepository: MockCadenceRepository(),
            groupRepository: MockGroupRepository(),
            personRepository: MockPersonRepository(),
            touchEventRepository: MockTouchEventRepository()
        )

        settingsViewModel.replayTutorial()
        let result = WalkthroughAutoStart.suppress(repository: repo)

        XCTAssertEqual(result?.tutorialCompleted, false, "Replay must still reach WalkthroughHost")
    }

    func test_onboardingNotDone_isLeftAlone() {
        repo.settings?.onboardingCompleted = false
        let result = WalkthroughAutoStart.suppress(repository: repo)
        XCTAssertEqual(result?.tutorialCompleted, false)
        XCTAssertNil(result?.tutorialVersion)
        XCTAssertEqual(repo.saveCount, 0)
    }

    func test_replay_afterStamp_isNotRestamped() {
        WalkthroughAutoStart.suppress(repository: repo)
        let savesAfterStamp = repo.saveCount
        // Settings > Replay Tutorial flips only tutorialCompleted.
        repo.settings?.tutorialCompleted = false

        let result = WalkthroughAutoStart.suppress(repository: repo)

        XCTAssertEqual(result?.tutorialCompleted, false, "Replay must still reach WalkthroughHost")
        XCTAssertEqual(repo.saveCount, savesAfterStamp)
    }

    func test_alreadyCompleted_isNoOp() {
        repo.settings?.tutorialCompleted = true
        repo.settings?.tutorialVersion = "0.9"
        WalkthroughAutoStart.suppress(repository: repo)
        XCTAssertEqual(repo.saveCount, 0)
        XCTAssertEqual(repo.settings?.tutorialVersion, "0.9")
    }

    func test_whatsNewUpgradePath_doesNotReopenTutorial() {
        WalkthroughAutoStart.suppress(repository: repo)
        repo.settings?.lastSeenAppVersion = "0.1.0"

        _ = WhatsNewService.contentToPresent(repository: repo, currentVersion: "9.9.9")
        let result = WalkthroughAutoStart.suppress(repository: repo)

        XCTAssertEqual(result?.tutorialCompleted, true)
        XCTAssertEqual(result?.tutorialVersion, WalkthroughCoordinator.currentVersion)
    }
}

// MARK: - Test helpers

extension MockSettingsRepository {
    static func makeSettings() -> AppSettings {
        AppSettings(
            id: AppSettings.singletonId,
            theme: .system,
            notificationsEnabled: false,
            breachTimeOfDay: LocalTime(hour: 18, minute: 0),
            digestEnabled: false,
            digestDay: .friday,
            digestTime: LocalTime(hour: 18, minute: 0),
            notificationGrouping: .perType,
            badgeCountShowDueSoon: false,
            dueSoonWindowDays: 3,
            demoModeEnabled: false,
            analyticsEnabled: true,
            hideContactNamesInNotifications: false,
            birthdayNotificationsEnabled: false,
            birthdayNotificationTime: LocalTime(hour: 9, minute: 0),
            birthdayIgnoreSnoozePause: true,
            lastContactsSyncAt: nil,
            onboardingCompleted: true,
            appVersion: ""
        )
    }
}
