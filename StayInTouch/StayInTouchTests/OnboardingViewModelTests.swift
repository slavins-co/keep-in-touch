//
//  OnboardingViewModelTests.swift
//  KeepInTouchTests
//
//  Created by Codex on 2/24/26.
//

import Contacts
import XCTest
@testable import StayInTouch

@MainActor
final class OnboardingViewModelTests: XCTestCase {
    private var personRepo: MockPersonRepository!
    private var cadenceRepo: MockCadenceRepository!
    private var settingsRepo: MockSettingsRepository!
    /// Imports and sample data go here, never into the app's own store.
    private var stack: CoreDataStack!
    private var monthlyGroupId: UUID!
    private var sut: OnboardingViewModel!

    override func setUp() async throws {
        try await super.setUp()
        monthlyGroupId = UUID()
        personRepo = MockPersonRepository()
        cadenceRepo = MockCadenceRepository()
        cadenceRepo.cadences = [
            TestFactory.makeCadence(id: monthlyGroupId, name: "Monthly", frequencyDays: 30),
            TestFactory.makeCadence(name: "Weekly", frequencyDays: 7)
        ]
        settingsRepo = MockSettingsRepository()
        settingsRepo.settings = TestFactory.makeSettings()
        // `AnalyticsConsentTests` covers the ask (#570); here it is behind us.
        settingsRepo.settings?.analyticsAnswered = true
        stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: true)

        sut = OnboardingViewModel(
            coreDataStack: stack,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            settingsRepository: settingsRepo
        )
    }

    // MARK: - Step Transitions

    func testInitialStepIsWelcome() {
        XCTAssertEqual(sut.step, .welcome)
    }

    func testGoToContactsPermission() {
        sut.goToContactsPermission()
        XCTAssertEqual(sut.step, .contactsPermission)
    }

    func testSkipContactsPermissionGoesToRequired() {
        sut.skipContactsPermission()
        XCTAssertEqual(sut.step, .contactsRequired)
    }

    func testContinueFromContactPickerEmptySkipsToNotifications() {
        sut.selectedContactIds = []
        sut.continueFromContactPicker()
        XCTAssertEqual(sut.step, .notificationsPermission)
    }

    func testContinueFromContactPickerWithSelectionGoesToGroupAssignment() {
        let contact = ContactSummary(identifier: "abc123", displayName: "Alice", initials: "AL")
        sut.contacts = [contact]
        sut.selectedContactIds = ["abc123"]

        sut.continueFromContactPicker()

        XCTAssertEqual(sut.step, .groupAssignment)
    }

    func testContinueFromContactsRequiredGoesToNotifications() {
        sut.continueFromContactsRequired()
        XCTAssertEqual(sut.step, .notificationsPermission)
    }

    func testSkipNotificationsCompletesOnboarding() {
        sut.skipNotifications()
        XCTAssertTrue(sut.isCompleting)
        XCTAssertTrue(settingsRepo.settings?.onboardingCompleted == true)
        // I22 (#448): no fixed sleep. With no view attached nothing animates,
        // so SwiftUI runs the finish animation's completion right away.
        XCTAssertTrue(sut.isOnboardingCompleted)
    }

    // MARK: - Contact Selection

    func testToggleSelectionAddsContact() {
        sut.toggleSelection(for: "abc123")
        XCTAssertTrue(sut.selectedContactIds.contains("abc123"))
    }

    func testToggleSelectionRemovesContact() {
        sut.selectedContactIds = ["abc123"]
        sut.toggleSelection(for: "abc123")
        XCTAssertFalse(sut.selectedContactIds.contains("abc123"))
    }

    func testFilteredContactsReturnsAllWhenSearchEmpty() {
        sut.contacts = [
            ContactSummary(identifier: "1", displayName: "Alice", initials: "AL"),
            ContactSummary(identifier: "2", displayName: "Bob", initials: "BO"),
            ContactSummary(identifier: "3", displayName: "Charlie", initials: "CH")
        ]
        sut.searchText = ""

        XCTAssertEqual(sut.filteredContacts.count, 3)
    }

    func testFilteredContactsFiltersBySearchText() {
        sut.contacts = [
            ContactSummary(identifier: "1", displayName: "Alice", initials: "AL"),
            ContactSummary(identifier: "2", displayName: "Bob", initials: "BO")
        ]
        sut.searchText = "Ali"

        XCTAssertEqual(sut.filteredContacts.count, 1)
        XCTAssertEqual(sut.filteredContacts.first?.displayName, "Alice")
    }

    // MARK: - Relaunch before finishing (#587)

    func testRelaunchAfterImport_asksAboutStatsWhenNotAnsweredYet() throws {
        let repo = CoreDataPersonRepository(context: stack.viewContext)
        try repo.save(TestFactory.makePerson(name: "Person", cadenceId: monthlyGroupId))

        let relaunched = OnboardingViewModel(coreDataStack: stack)
        relaunched.start()

        XCTAssertEqual(relaunched.step, .analyticsConsent)
        XCTAssertFalse(relaunched.canGoBack)
    }

    func testRelaunchAfterImportStaysAtNotifications() throws {
        let repo = CoreDataPersonRepository(context: stack.viewContext)
        try repo.batchSave((1...12).map { TestFactory.makePerson(name: "Person \($0)", cadenceId: monthlyGroupId) })
        let settingsRepo = CoreDataAppSettingsRepository(context: stack.viewContext)
        var settings = try XCTUnwrap(settingsRepo.fetch())
        settings.analyticsAnswered = true
        try settingsRepo.save(settings)

        let relaunched = OnboardingViewModel(coreDataStack: stack)
        relaunched.start()

        XCTAssertEqual(relaunched.step, .notificationsPermission)
        XCTAssertFalse(relaunched.canGoBack)
    }

    func testRelaunchWithOnlySamplePeopleStartsAtWelcome() throws {
        let repo = CoreDataPersonRepository(context: stack.viewContext)
        try repo.save(TestFactory.makePerson(name: "Sample", cadenceId: monthlyGroupId, isDemoData: true))

        let relaunched = OnboardingViewModel(coreDataStack: stack)
        relaunched.start()

        XCTAssertEqual(relaunched.step, .welcome)
    }

    // MARK: - Cadence Selection

    func testSelectedGroupIdDefaultsToMonthly() {
        XCTAssertEqual(sut.selectedCadenceId, monthlyGroupId)
    }

    func testSelectedGroupIdFallsToFirstGroupWhenNoMonthly() {
        let firstId = UUID()
        cadenceRepo.cadences = [
            TestFactory.makeCadence(id: firstId, name: "Biweekly"),
            TestFactory.makeCadence(name: "Quarterly")
        ]
        settingsRepo.settings = TestFactory.makeSettings()

        let vm = OnboardingViewModel(
            coreDataStack: stack,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            settingsRepository: settingsRepo
        )

        XCTAssertEqual(vm.selectedCadenceId, firstId)
    }

    func testSeedGroupSelectionsUsesDefaultGroup() {
        let contact1 = ContactSummary(identifier: "c1", displayName: "Alice", initials: "AL")
        let contact2 = ContactSummary(identifier: "c2", displayName: "Bob", initials: "BO")
        sut.contacts = [contact1, contact2]
        sut.selectedContactIds = ["c1", "c2"]

        sut.continueFromContactPicker()

        XCTAssertEqual(sut.contactGroupSelections["c1"], monthlyGroupId)
        XCTAssertEqual(sut.contactGroupSelections["c2"], monthlyGroupId)
    }

    // MARK: - Onboarding Completion

    func testCompleteOnboardingSavesSettings() {
        sut.skipNotifications()

        // Settings saved immediately (before animation delay)
        XCTAssertTrue(settingsRepo.settings?.onboardingCompleted == true)
        // #402: tour stamped in the same save so it never flashes after onboarding
        XCTAssertEqual(settingsRepo.settings?.tutorialCompleted, true)
        XCTAssertEqual(settingsRepo.settings?.tutorialVersion, WalkthroughCoordinator.currentVersion)
        // The hand-off to Home runs in the finish animation's completion.
        XCTAssertTrue(sut.isOnboardingCompleted)
    }


    func testDemoDataPathEnablesDemoMode() {
        sut.useDemoData = true
        sut.continueFromContactsRequired()

        XCTAssertTrue(settingsRepo.settings?.demoModeEnabled == true)
    }

    // MARK: - Loading State

    func testLoadingSetsToFalseAfterInit() {
        XCTAssertFalse(sut.isLoading)
    }

    func testGroupsPopulatedAfterInit() {
        XCTAssertEqual(sut.cadences.count, 2)
    }

    // MARK: - Back Navigation

    func testCanGoBackIsFalseAtStart() {
        XCTAssertFalse(sut.canGoBack)
    }

    func testCanGoBackIsTrueAfterFirstTransition() {
        sut.goToContactsPermission()
        XCTAssertTrue(sut.canGoBack)
    }

    func testGoBackReturnsToWelcomeFromContactsPermission() {
        sut.goToContactsPermission()
        sut.goBack()
        XCTAssertEqual(sut.step, .welcome)
        XCTAssertFalse(sut.canGoBack)
    }

    func testGoBackTraversesFullHistory() {
        sut.goToContactsPermission()
        sut.skipContactsPermission()
        sut.continueFromContactsRequired()

        XCTAssertEqual(sut.step, .notificationsPermission)

        sut.goBack()
        XCTAssertEqual(sut.step, .contactsRequired)

        sut.goBack()
        XCTAssertEqual(sut.step, .contactsPermission)

        sut.goBack()
        XCTAssertEqual(sut.step, .welcome)
        XCTAssertFalse(sut.canGoBack)
    }

    func testGoBackDoesNothingWhenAtStart() {
        sut.goBack()
        XCTAssertEqual(sut.step, .welcome)
    }

    func testGoBackPreservesSelectedContactIds() {
        sut.goToContactsPermission()
        sut.selectedContactIds = ["abc", "def"]

        sut.goBack()
        XCTAssertEqual(sut.step, .welcome)
        XCTAssertEqual(sut.selectedContactIds, ["abc", "def"])
    }

    func testStartResetsHistory() {
        sut.goToContactsPermission()
        sut.skipContactsPermission()
        XCTAssertTrue(sut.canGoBack)

        sut.start()
        XCTAssertFalse(sut.canGoBack)
        XCTAssertEqual(sut.step, .welcome)
    }

    func testGoBackFromGroupAssignmentPreservesSelections() {
        // Test the group assignment → contact picker back path
        // We verify via the contactsRequired → notifications path instead,
        // since requestContactsPermission requires real CNContactStore.
        let contact = ContactSummary(identifier: "abc123", displayName: "Alice", initials: "AL")
        sut.contacts = [contact]
        sut.selectedContactIds = ["abc123"]

        sut.goToContactsPermission()
        sut.skipContactsPermission()
        sut.continueFromContactsRequired()

        // Selections should still be preserved after navigating
        XCTAssertTrue(sut.selectedContactIds.contains("abc123"))

        sut.goBack()
        XCTAssertEqual(sut.step, .contactsRequired)
        XCTAssertTrue(sut.selectedContactIds.contains("abc123"))
    }

    // MARK: - Progress

    func testShowsProgressIsFalseAtWelcome() {
        XCTAssertFalse(sut.showsProgress)
    }

    func testShowsProgressIsTrueAfterWelcome() {
        sut.goToContactsPermission()
        XCTAssertTrue(sut.showsProgress)
    }

    func testProgressFractionIsZeroAtWelcome() {
        XCTAssertEqual(sut.progressFraction, 0.0, accuracy: 0.01)
    }

    func testProgressFractionAtContactsPermission() {
        sut.goToContactsPermission()
        XCTAssertEqual(sut.progressFraction, 0.15, accuracy: 0.01)
    }

    func testProgressAdvancesFromContactsPermissionToContactsRequired() {
        sut.goToContactsPermission()
        let permissionProgress = sut.progressFraction

        sut.skipContactsPermission()
        let requiredProgress = sut.progressFraction

        XCTAssertGreaterThan(requiredProgress, permissionProgress)
        XCTAssertEqual(requiredProgress, 0.3, accuracy: 0.01)
    }

    func testProgressAtNotificationsViaSkipPath() {
        sut.goToContactsPermission()
        sut.skipContactsPermission()
        sut.continueFromContactsRequired()
        XCTAssertEqual(sut.progressFraction, 0.85, accuracy: 0.01)
    }

    func testProgressAlwaysAdvancesOnForwardNavigation() {
        var previousFraction = sut.progressFraction

        sut.goToContactsPermission()
        XCTAssertGreaterThan(sut.progressFraction, previousFraction)
        previousFraction = sut.progressFraction

        sut.skipContactsPermission()
        XCTAssertGreaterThan(sut.progressFraction, previousFraction)
        previousFraction = sut.progressFraction

        sut.continueFromContactsRequired()
        XCTAssertGreaterThan(sut.progressFraction, previousFraction)
        previousFraction = sut.progressFraction

        sut.skipNotifications()
        XCTAssertGreaterThan(sut.progressFraction, previousFraction)
    }

    // MARK: - Completion Animation

    func testIsCompletingStartsFalse() {
        XCTAssertFalse(sut.isCompleting)
    }

    func testCompletionSetsIsCompletingBeforeOnboardingCompleted() {
        sut.skipNotifications()

        // isCompleting should be true immediately
        XCTAssertTrue(sut.isCompleting)
        // Progress should be 1.0 during completion
        XCTAssertEqual(sut.progressFraction, 1.0, accuracy: 0.01)
    }

    // MARK: - Last Touch Seeding Step

    func testContinueFromGroupAssignmentGoesToLastTouchSeeding() {
        let contact = ContactSummary(identifier: "abc123", displayName: "Alice", initials: "AL")
        sut.contacts = [contact]
        sut.selectedContactIds = ["abc123"]

        sut.continueFromContactPicker()
        XCTAssertEqual(sut.step, .groupAssignment)

        sut.continueFromGroupAssignment()
        XCTAssertEqual(sut.step, .lastTouchSeeding)
    }

    func testContinueFromLastTouchSeedingGoesToNotifications() async throws {
        let contact = ContactSummary(identifier: "abc123", displayName: "Alice", initials: "AL")
        sut.contacts = [contact]
        sut.selectedContactIds = ["abc123"]

        sut.continueFromContactPicker()
        sut.continueFromGroupAssignment()
        XCTAssertEqual(sut.step, .lastTouchSeeding)

        sut.continueFromLastTouchSeeding()
        // Allow Task to complete
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(sut.step, .notificationsPermission)
    }

    func testProgressFractionAtLastTouchSeeding() {
        let contact = ContactSummary(identifier: "abc123", displayName: "Alice", initials: "AL")
        sut.contacts = [contact]
        sut.selectedContactIds = ["abc123"]

        sut.continueFromContactPicker()
        sut.continueFromGroupAssignment()

        XCTAssertEqual(sut.progressFraction, 0.7, accuracy: 0.01)
    }

    func testLastTouchSelectionsDefaultToCantRemember() {
        let contact = ContactSummary(identifier: "abc123", displayName: "Alice", initials: "AL")
        sut.contacts = [contact]
        sut.selectedContactIds = ["abc123"]

        sut.continueFromContactPicker()
        sut.continueFromGroupAssignment()

        XCTAssertEqual(sut.contactLastTouchSelections["abc123"], .cantRemember)
    }

    func testGoBackFromLastTouchSeedingPreservesSelections() {
        let contact = ContactSummary(identifier: "abc123", displayName: "Alice", initials: "AL")
        sut.contacts = [contact]
        sut.selectedContactIds = ["abc123"]

        sut.continueFromContactPicker()
        sut.continueFromGroupAssignment()
        sut.contactLastTouchSelections["abc123"] = .thisMonth

        sut.goBack()
        XCTAssertEqual(sut.step, .groupAssignment)
        XCTAssertEqual(sut.contactLastTouchSelections["abc123"], .thisMonth)
    }

    func testProgressAdvancesThroughLastTouchSeeding() {
        let contact = ContactSummary(identifier: "abc123", displayName: "Alice", initials: "AL")
        sut.contacts = [contact]
        sut.selectedContactIds = ["abc123"]

        sut.continueFromContactPicker()
        let groupProgress = sut.progressFraction

        sut.continueFromGroupAssignment()
        let seedProgress = sut.progressFraction

        XCTAssertGreaterThan(seedProgress, groupProgress)
    }

    // MARK: - Navigation path (#401)

    func testPathMirrorsPushedSteps() {
        sut.goToContactsPermission()
        sut.skipContactsPermission()
        XCTAssertEqual(sut.rootStep, .welcome)
        XCTAssertEqual(sut.path, [.contactsPermission, .contactsRequired])
    }

    func testUpdatePathAppliesSwipeBack() {
        sut.goToContactsPermission()
        sut.skipContactsPermission()
        sut.updatePath([.contactsPermission])
        XCTAssertEqual(sut.step, .contactsPermission)
    }

    func testUpdatePathIgnoredWhileImporting() {
        sut.goToContactsPermission()
        sut.isImporting = true
        sut.updatePath([])
        XCTAssertEqual(sut.step, .contactsPermission)
        XCTAssertFalse(sut.canGoBack)
    }

    func testImportResetsPathSoBackCannotReturnToPreImportSteps() async throws {
        let vm = OnboardingViewModel(
            coreDataStack: stack,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            settingsRepository: settingsRepo
        )
        vm.contacts = [ContactSummary(identifier: "abc123", displayName: "Sample Person", initials: "SP")]
        vm.selectedContactIds = ["abc123"]
        vm.goToContactsPermission()
        vm.continueFromContactPicker()
        vm.continueFromGroupAssignment()
        XCTAssertEqual(vm.step, .lastTouchSeeding)

        vm.continueFromLastTouchSeeding()
        for _ in 0..<100 where vm.step != .notificationsPermission {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(vm.rootStep, .notificationsPermission)
        XCTAssertEqual(vm.path, [])
        XCTAssertFalse(vm.canGoBack)

        vm.goBack()
        XCTAssertEqual(vm.step, .notificationsPermission)
    }

    func testStartAfterImportDoesNotRewindToWelcome() async throws {
        let vm = OnboardingViewModel(
            coreDataStack: stack,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            settingsRepository: settingsRepo
        )
        vm.contacts = [ContactSummary(identifier: "abc123", displayName: "Sample Person", initials: "SP")]
        vm.selectedContactIds = ["abc123"]
        vm.continueFromContactPicker()
        vm.continueFromGroupAssignment()
        vm.continueFromLastTouchSeeding()
        for _ in 0..<100 where vm.isImporting || vm.step != .notificationsPermission {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(vm.rootStep, .notificationsPermission)

        vm.start()

        XCTAssertEqual(vm.rootStep, .notificationsPermission)
        XCTAssertEqual(vm.step, .notificationsPermission)
    }

    // MARK: - Free cap in the picker (#401)

    private func selectFreeLimit() {
        for index in 0..<ProConfig.freeContactLimit {
            sut.toggleSelection(for: "id-\(index)")
        }
    }

    func testThirteenthPickIsNotSelectedForFreeUser() {
        selectFreeLimit()
        XCTAssertEqual(sut.selectedContactIds.count, ProConfig.freeContactLimit)
        XCTAssertFalse(sut.showsCapNotice)

        sut.toggleSelection(for: "id-extra")

        XCTAssertEqual(sut.selectedContactIds.count, ProConfig.freeContactLimit)
        XCTAssertFalse(sut.selectedContactIds.contains("id-extra"))
        XCTAssertTrue(sut.showsCapNotice)
    }

    func testContinueStillWorksAtCap() {
        sut.contacts = (0..<ProConfig.freeContactLimit).map {
            ContactSummary(identifier: "id-\($0)", displayName: "Sample Person \($0)", initials: "SP")
        }
        selectFreeLimit()
        sut.toggleSelection(for: "id-extra")

        sut.continueFromContactPicker()

        XCTAssertEqual(sut.step, .groupAssignment)
    }

    func testDeselectingBelowCapHidesNotice() {
        selectFreeLimit()
        sut.toggleSelection(for: "id-extra")
        XCTAssertTrue(sut.showsCapNotice)

        sut.toggleSelection(for: "id-0")

        XCTAssertFalse(sut.showsCapNotice)
        XCTAssertEqual(sut.selectedContactIds.count, ProConfig.freeContactLimit - 1)
    }

    func testBatchSelectionPastCapIsBlockedWhole() {
        sut.toggleSelection(for: "kept")
        let ids = Set((0..<(ProConfig.freeContactLimit + 3)).map { "id-\($0)" }).union(["kept"])
        sut.updateSelection(ids)
        XCTAssertEqual(sut.selectedContactIds, ["kept"])
        XCTAssertTrue(sut.showsCapNotice)
    }

    func testBatchSelectionWithinCapAddsAll() {
        let ids = Set((0..<ProConfig.freeContactLimit).map { "id-\($0)" })
        sut.updateSelection(ids)
        XCTAssertEqual(sut.selectedContactIds, ids)
        XCTAssertFalse(sut.showsCapNotice)
    }

    func testContinueReChecksCapWhenProLapses() {
        sut.contacts = (0...ProConfig.freeContactLimit).map {
            ContactSummary(identifier: "id-\($0)", displayName: "Sample Person \($0)", initials: "SP")
        }
        sut.isPro = true
        sut.updateSelection(Set(sut.contacts.map(\.identifier)))
        XCTAssertEqual(sut.selectedContactIds.count, ProConfig.freeContactLimit + 1)
        sut.goToContactsPermission()

        sut.isPro = false
        sut.continueFromContactPicker()

        XCTAssertEqual(sut.step, .contactsPermission)
        XCTAssertTrue(sut.showsCapNotice)
    }

    // MARK: - Picker never dead-ends (#401)

    func testPickerActionReadsSkipWithNobodySelected() {
        sut.contacts = [ContactSummary(identifier: "s1", displayName: "Sample Person", initials: "SP")]
        XCTAssertEqual(sut.contactPickerContinueTitle, "Skip")
        sut.toggleSelection(for: "s1")
        XCTAssertEqual(sut.contactPickerContinueTitle, "Continue")
    }

    func testSkipFromPickerWithContactsListedGoesToNotifications() {
        sut.contacts = [ContactSummary(identifier: "s1", displayName: "Sample Person", initials: "SP")]
        sut.continueFromContactPicker()
        XCTAssertEqual(sut.step, .notificationsPermission)
    }

    func testProUserIsNotCapped() {
        sut.isPro = true
        selectFreeLimit()
        sut.toggleSelection(for: "id-extra")
        XCTAssertEqual(sut.selectedContactIds.count, ProConfig.freeContactLimit + 1)
        XCTAssertFalse(sut.showsCapNotice)
    }

    func testBecomingProHidesCapNotice() {
        selectFreeLimit()
        sut.toggleSelection(for: "id-extra")
        sut.isPro = true
        XCTAssertFalse(sut.showsCapNotice)
    }

    // MARK: - Repeated taps (#401)

    func testRepeatedPushOfSameStepDoesNotStackTwice() {
        sut.goToContactsPermission()
        sut.goToContactsPermission()
        XCTAssertEqual(sut.path, [.contactsPermission])
    }

    func testSecondNotNowDoesNotCompleteOnboardingTwice() {
        sut.skipNotifications()
        settingsRepo.settings?.onboardingCompleted = false

        sut.skipNotifications()

        XCTAssertEqual(settingsRepo.settings?.onboardingCompleted, false, "The second tap must not save again")
    }

    func testEveryBlockedPickIsAnnounced() {
        var announcements: [String] = []
        let vm = OnboardingViewModel(
            coreDataStack: stack,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            settingsRepository: settingsRepo,
            announce: { announcements.append($0) }
        )
        for index in 0..<ProConfig.freeContactLimit {
            vm.toggleSelection(for: "id-\(index)")
        }
        XCTAssertTrue(announcements.isEmpty)

        vm.toggleSelection(for: "id-extra")
        vm.toggleSelection(for: "id-extra")

        XCTAssertEqual(announcements, [OnboardingViewModel.capMessage, OnboardingViewModel.capMessage])
    }

    // MARK: - Search does not drop hidden selections (#401)

    private func makeSearchableContacts() {
        sut.contacts = [
            ContactSummary(identifier: "a", displayName: "Sample Alpha", initials: "SA"),
            ContactSummary(identifier: "b", displayName: "Sample Bravo", initials: "SB")
        ]
    }

    func testListSelectionKeepsPeopleHiddenBySearch() {
        makeSearchableContacts()
        sut.toggleSelection(for: "a")
        sut.searchText = "Bravo"

        // The List only reports rows it is showing.
        sut.updateVisibleSelection(["b"])

        XCTAssertEqual(sut.selectedContactIds, ["a", "b"])
    }

    func testListSelectionStillRemovesVisiblePeopleDuringSearch() {
        makeSearchableContacts()
        sut.updateSelection(["a", "b"])
        sut.searchText = "Bravo"

        sut.updateVisibleSelection([])

        XCTAssertEqual(sut.selectedContactIds, ["a"])
    }

    // MARK: - Limited Contacts access (#401)

    func testLimitedAccessWithNoSharedContactsShowsEmptyState() throws {
        let vm = OnboardingViewModel(
            coreDataStack: stack,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            settingsRepository: settingsRepo,
            contactsAuthorizationStatus: { .limited }
        )
        vm.contacts = []
        XCTAssertTrue(vm.isLimitedAccess)
        XCTAssertTrue(vm.showsLimitedEmptyState)

        vm.contacts = [ContactSummary(identifier: "s1", displayName: "Sample Person", initials: "SP")]
        XCTAssertFalse(vm.showsLimitedEmptyState)
    }

    func testFullAccessWithNoContactsIsNotLimitedEmptyState() {
        let vm = OnboardingViewModel(
            coreDataStack: stack,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            settingsRepository: settingsRepo,
            contactsAuthorizationStatus: { .authorized }
        )
        vm.contacts = []
        XCTAssertFalse(vm.isLimitedAccess)
        XCTAssertFalse(vm.showsLimitedEmptyState)
    }

    // MARK: - Frequency and last connected lists (#401 O3)

    private func selectSamplePeople() {
        sut.contacts = [
            ContactSummary(identifier: "c", displayName: "Sample Person C", initials: "SC"),
            ContactSummary(identifier: "num", displayName: "2nd Sample", initials: "2S"),
            ContactSummary(identifier: "a", displayName: "Sample Person A", initials: "SA"),
            ContactSummary(identifier: "b", displayName: "Another Sample", initials: "AS"),
            ContactSummary(identifier: "unselected", displayName: "Unpicked Sample", initials: "US")
        ]
        sut.selectedContactIds = ["c", "num", "a", "b"]
        sut.continueFromContactPicker()
    }

    func testSelectedContactsFollowPickerOrder() {
        selectSamplePeople()
        XCTAssertEqual(
            sut.selectedContactsInPickerOrder.map(\.identifier),
            ["b", "a", "c", "num"]
        )
    }

    /// #591
    func testPickerOrderIgnoresAccentsAndCase() {
        let names = ["Zed", "andy", "Élodie", "Anne"]
        sut.contacts = names.map { ContactSummary(identifier: $0, displayName: $0, initials: "") }
        sut.selectedContactIds = Set(names)
        XCTAssertEqual(sut.selectedContactsInPickerOrder.map(\.displayName), ["andy", "Anne", "Élodie", "Zed"])
    }

    func testSetAllCadenceAppliesToEveryPerson() throws {
        selectSamplePeople()
        let weekly = try XCTUnwrap(cadenceRepo.cadences.first { $0.name == "Weekly" })

        sut.applyCadenceToAll(weekly.id)

        XCTAssertEqual(sut.contactGroupSelections.count, 4)
        for id in sut.selectedContactIds {
            XCTAssertEqual(sut.contactGroupSelections[id], weekly.id)
        }
        XCTAssertNil(sut.contactGroupSelections["unselected"])
        XCTAssertEqual(sut.sharedCadenceId, weekly.id)
    }

    func testSharedCadenceIsNilWhenPeopleDiffer() throws {
        selectSamplePeople()
        XCTAssertEqual(sut.sharedCadenceId, monthlyGroupId)
        let weekly = try XCTUnwrap(cadenceRepo.cadences.first { $0.name == "Weekly" })

        sut.contactGroupSelections["a"] = weekly.id

        XCTAssertNil(sut.sharedCadenceId)
    }

    func testSetAllLastTouchAppliesToEveryPerson() {
        selectSamplePeople()
        sut.continueFromGroupAssignment()
        XCTAssertEqual(sut.sharedLastTouch, .cantRemember)

        sut.applyLastTouchToAll(.thisMonth)

        XCTAssertEqual(sut.contactLastTouchSelections.count, 4)
        for id in sut.selectedContactIds {
            XCTAssertEqual(sut.contactLastTouchSelections[id], .thisMonth)
        }
        XCTAssertEqual(sut.sharedLastTouch, .thisMonth)

        sut.contactLastTouchSelections["a"] = .thisWeek
        XCTAssertNil(sut.sharedLastTouch)
    }

    // MARK: - Contacts required primary action (#401 O2)

    func testContactsAccessNeedsSettingsOnlyWhenDeniedOrRestricted() {
        let statuses: [(CNAuthorizationStatus, Bool)] = [
            (.denied, true), (.restricted, true), (.notDetermined, false), (.authorized, false)
        ]
        for (status, expected) in statuses {
            let vm = OnboardingViewModel(
                coreDataStack: stack,
                personRepository: personRepo,
                cadenceRepository: cadenceRepo,
                settingsRepository: settingsRepo,
                contactsAuthorizationStatus: { status }
            )
            XCTAssertEqual(vm.contactsAccessNeedsSettings, expected, "status \(status.rawValue)")
        }
    }

    // MARK: - O2/O3 review fixes (#401)

    private func makeContactsVM(
        status: StatusBox,
        granted: Bool,
        requests: RequestCounter = RequestCounter()
    ) -> OnboardingViewModel {
        OnboardingViewModel(
            coreDataStack: stack,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            settingsRepository: settingsRepo,
            contactsAuthorizationStatus: { status.value },
            requestContactsAccess: {
                await requests.record()
                // Long enough for a second tap to arrive mid-request.
                try? await Task.sleep(for: .milliseconds(100))
                return granted
            },
            fetchContacts: { [ContactSummary(identifier: "s1", displayName: "Sample Person", initials: "SP")] }
        )
    }

    func testDenialFromRequiredSwitchesToOpenSettings() async {
        let status = StatusBox(.notDetermined)
        let vm = makeContactsVM(status: status, granted: false)
        vm.skipContactsPermission()
        XCTAssertFalse(vm.contactsAccessNeedsSettings)

        status.value = .denied
        await vm.requestContactsPermissionFromRequired()

        XCTAssertTrue(vm.contactsAccessNeedsSettings)
        XCTAssertEqual(vm.step, .contactsRequired)
    }

    func testReturningFromSettingsWithAccessContinuesToPicker() async {
        let status = StatusBox(.denied)
        let vm = makeContactsVM(status: status, granted: false)
        vm.skipContactsPermission()
        XCTAssertTrue(vm.contactsAccessNeedsSettings)

        status.value = .authorized
        await vm.contactsAuthorizationMayHaveChanged()

        XCTAssertFalse(vm.contactsAccessNeedsSettings)
        XCTAssertEqual(vm.step, .contactPicker)
        XCTAssertEqual(vm.contacts.map(\.identifier), ["s1"])
    }

    /// A Contacts card can hold only a phone number. Its row would be blank (#574).
    func testPicker_leavesOutCardsWithoutAName() async {
        let status = StatusBox(.denied)
        let vm = OnboardingViewModel(
            coreDataStack: stack,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            settingsRepository: settingsRepo,
            contactsAuthorizationStatus: { status.value },
            requestContactsAccess: { true },
            fetchContacts: {
                [ContactSummary(identifier: "named", displayName: "Sample Person", initials: "SP"),
                 ContactSummary(identifier: "blank", displayName: " ", initials: "")]
            }
        )
        vm.skipContactsPermission()
        status.value = .authorized
        await vm.contactsAuthorizationMayHaveChanged()
        XCTAssertEqual(vm.contacts.map(\.identifier), ["named"])
    }

    func testReturningFromSettingsStillDeniedStays() async {
        let status = StatusBox(.denied)
        let vm = makeContactsVM(status: status, granted: false)
        vm.skipContactsPermission()

        await vm.contactsAuthorizationMayHaveChanged()

        XCTAssertEqual(vm.step, .contactsRequired)
    }

    func testAuthorizationChangeOffRequiredScreenDoesNotNavigate() async {
        let status = StatusBox(.authorized)
        let vm = makeContactsVM(status: status, granted: true)
        vm.goToContactsPermission()

        await vm.contactsAuthorizationMayHaveChanged()

        XCTAssertEqual(vm.step, .contactsPermission)
    }

    func testContinueWithoutContactsSkipsSampleData() {
        sut.useDemoData = true
        sut.skipContactsPermission()

        sut.continueWithoutContacts()

        XCTAssertFalse(sut.useDemoData)
        XCTAssertEqual(sut.step, .notificationsPermission)
        XCTAssertNotEqual(settingsRepo.settings?.demoModeEnabled, true)
    }

    func testDoubleTapContinueOnContactsPermissionPushesPickerOnce() async {
        let requests = RequestCounter()
        let vm = makeContactsVM(status: StatusBox(.authorized), granted: true, requests: requests)
        vm.goToContactsPermission()

        async let first: Void = vm.requestContactsPermission()
        async let second: Void = vm.requestContactsPermission()
        _ = await (first, second)

        XCTAssertEqual(vm.path, [.contactsPermission, .contactPicker])
        let count = await requests.count
        XCTAssertEqual(count, 1)
    }

    func testSharedValuesUseRowFallbacksWhenUnseeded() {
        sut.contacts = [
            ContactSummary(identifier: "a", displayName: "Sample Person A", initials: "SA"),
            ContactSummary(identifier: "b", displayName: "Sample Person B", initials: "SB")
        ]
        sut.selectedContactIds = ["a", "b"]
        sut.contactLastTouchSelections["a"] = .cantRemember

        XCTAssertEqual(sut.sharedCadenceId, monthlyGroupId)
        XCTAssertEqual(sut.sharedLastTouch, .cantRemember)
    }

    func testSkippingNotificationsDoesNotCelebrate() {
        sut.skipNotifications()
        XCTAssertTrue(sut.isCompleting)
        XCTAssertFalse(sut.celebratesFinish)
    }

    // MARK: - Step layout placement (P22, #464)

    func testStepLayoutPinsEveryActionBelowAccessibilitySizes() {
        let placement = OnboardingActionPlacement(isAccessibilitySize: false)
        XCTAssertTrue(placement.showsHero)
        XCTAssertFalse(placement.secondariesScroll)
        XCTAssertFalse(placement.showsHairline)
    }

    func testStepLayoutScrollsSecondariesAndHidesHeroAtAccessibilitySizes() {
        let placement = OnboardingActionPlacement(isAccessibilitySize: true)
        XCTAssertFalse(placement.showsHero)
        XCTAssertTrue(placement.secondariesScroll)
        XCTAssertTrue(placement.showsHairline)
    }

    // MARK: - Failed import and denied Contacts (#396)

    func testFailedImportKeepsBackPathForRetry() async throws {
        // An empty in-memory store has no cadences, so the import service cannot
        // assign one and reports failure: nothing is saved, so back must still work.
        let emptyStack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: false)
        let vm = OnboardingViewModel(
            coreDataStack: emptyStack,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            settingsRepository: settingsRepo
        )
        let contact = ContactSummary(identifier: "abc123", displayName: "Alice", initials: "AL")
        vm.contacts = [contact]
        vm.selectedContactIds = ["abc123"]
        vm.continueFromContactPicker()
        vm.continueFromGroupAssignment()
        XCTAssertEqual(vm.step, .lastTouchSeeding)

        vm.continueFromLastTouchSeeding()
        // Poll for the import Task to finish instead of a fixed sleep (CI timing).
        let deadline = Date().addingTimeInterval(5)
        while vm.isImporting || !vm.canGoBack, Date() < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }

        XCTAssertFalse(vm.isImporting)
        XCTAssertEqual(vm.step, .lastTouchSeeding, "A failed import stays on this step so the user can retry")
        XCTAssertTrue(vm.canGoBack, "A failed import must keep the back path")
        vm.goBack()
        XCTAssertEqual(vm.step, .groupAssignment)
    }

    // MARK: - Leaving the sample-data path (#401)

    private func makeSampleDataVM(_ stack: CoreDataStack) -> OnboardingViewModel {
        OnboardingViewModel(
            coreDataStack: stack,
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            settingsRepository: settingsRepo,
            contactsAuthorizationStatus: { .authorized },
            requestContactsAccess: { true },
            fetchContacts: { [] }
        )
    }

    private func sampleCount(in stack: CoreDataStack) -> Int {
        CoreDataPersonRepository(context: stack.viewContext).fetchAll().filter(\.isDemoData).count
    }

    private func waitForSamples(in stack: CoreDataStack, present: Bool) async throws {
        let deadline = Date().addingTimeInterval(5)
        while (sampleCount(in: stack) > 0) != present, Date() < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    func testContinueWithoutContactsAfterSampleDataRemovesIt() async throws {
        let vm = makeSampleDataVM(stack)
        vm.skipContactsPermission()
        vm.useDemoData = true
        vm.continueFromContactsRequired()
        try await waitForSamples(in: stack, present: true)
        XCTAssertGreaterThan(sampleCount(in: stack), 0)

        vm.goBack()
        vm.continueWithoutContacts()
        try await waitForSamples(in: stack, present: false)

        XCTAssertEqual(sampleCount(in: stack), 0)
        XCTAssertEqual(settingsRepo.settings?.demoModeEnabled, false)
    }

    func testAllowingContactsAfterSampleDataRemovesIt() async throws {
        let vm = makeSampleDataVM(stack)
        vm.skipContactsPermission()
        vm.useDemoData = true
        vm.continueFromContactsRequired()
        try await waitForSamples(in: stack, present: true)

        vm.goBack()
        await vm.requestContactsPermissionFromRequired()
        try await waitForSamples(in: stack, present: false)

        XCTAssertEqual(vm.step, .contactPicker)
        XCTAssertEqual(sampleCount(in: stack), 0)
        XCTAssertEqual(settingsRepo.settings?.demoModeEnabled, false)
    }

    // MARK: - No surprise jumps to the picker (#401)

    func testReturningWithAccessUnchangedStaysOnRequiredScreen() async {
        let vm = makeContactsVM(status: StatusBox(.authorized), granted: true)
        vm.skipContactsPermission()

        await vm.contactsAuthorizationMayHaveChanged()

        XCTAssertEqual(vm.step, .contactsRequired)
    }

    func testMovingOnDuringContactsRequestCancelsThePickerPush() async throws {
        let requests = RequestCounter()
        let vm = makeContactsVM(status: StatusBox(.authorized), granted: true, requests: requests)
        vm.goToContactsPermission()
        let request = Task { await vm.requestContactsPermission() }
        while await requests.count == 0 { try await Task.sleep(for: .milliseconds(5)) }

        vm.skipContactsPermission()
        await request.value

        XCTAssertEqual(vm.path, [.contactsPermission, .contactsRequired])
    }

    func testMovingOnDuringRequiredRequestCancelsThePickerPush() async throws {
        let requests = RequestCounter()
        let vm = makeContactsVM(status: StatusBox(.authorized), granted: true, requests: requests)
        vm.skipContactsPermission()
        let request = Task { await vm.requestContactsPermissionFromRequired() }
        while await requests.count == 0 { try await Task.sleep(for: .milliseconds(5)) }

        vm.continueWithoutContacts()
        await request.value

        XCTAssertEqual(vm.step, .notificationsPermission)
    }

    // MARK: - Settings change on completion (#402)

    func testCompletionAnnouncesSettingsChangeBeforeHomeIsBuilt() {
        var onboardingWasDone: Bool?
        var handedOffAtAnnouncement: Bool?
        let repo = settingsRepo!
        let vm = sut!
        let token = NotificationCenter.default.addObserver(forName: .settingsDidChange, object: nil, queue: nil) { _ in
            MainActor.assumeIsolated {
                onboardingWasDone = repo.settings?.tutorialCompleted
                handedOffAtAnnouncement = vm.isOnboardingCompleted
            }
        }
        defer { NotificationCenter.default.removeObserver(token) }

        sut.skipNotifications()

        XCTAssertEqual(onboardingWasDone, true, "ContentView reloads before it first builds the main tabs")
        XCTAssertEqual(handedOffAtAnnouncement, false, "The announcement comes before the switch to Home")
        XCTAssertTrue(sut.isOnboardingCompleted)
    }

}

/// Mutable Contacts status for tests that change it mid-flow.
@MainActor
private final class StatusBox {
    var value: CNAuthorizationStatus
    init(_ value: CNAuthorizationStatus) { self.value = value }
}

private actor RequestCounter {
    private(set) var count = 0
    func record() { count += 1 }

}
