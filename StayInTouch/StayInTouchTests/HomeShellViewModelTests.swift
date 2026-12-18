//
//  HomeShellViewModelTests.swift
//  KeepInTouchTests
//
//  Home shell redesign (#382): summary line text, filter state, stable
//  identity across reloads, and swipe-to-log (#34).
//

import XCTest
@testable import StayInTouch

@MainActor
final class HomeShellViewModelTests: XCTestCase {
    private var personRepo: MockPersonRepository!
    private var cadenceRepo: MockCadenceRepository!
    private var groupRepo: MockGroupRepository!
    private var settingsRepo: MockSettingsRepository!
    private var touchRepo: MockTouchEventRepository!
    private let cadenceId = UUID()
    private var nicknameSuites: [String] = []

    override func setUp() async throws {
        personRepo = MockPersonRepository()
        cadenceRepo = MockCadenceRepository()
        cadenceRepo.cadences = [TestFactory.makeCadence(id: cadenceId, frequencyDays: 7)]
        groupRepo = MockGroupRepository()
        settingsRepo = MockSettingsRepository()
        touchRepo = MockTouchEventRepository()
    }

    override func tearDown() async throws {
        for suite in nicknameSuites {
            UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
        }
        nicknameSuites = []
    }

    /// Throwaway suite so tests never read the simulator's real App Group value.
    private func makeStore(showsNicknames: Bool) -> NicknameDisplayStore {
        let suite = "HomeShellViewModelTests-\(UUID())"
        nicknameSuites.append(suite)
        let defaults = UserDefaults(suiteName: suite)!
        let store = NicknameDisplayStore(defaults: defaults)
        store.showsNicknames = showsNicknames
        return store
    }

    private func makeViewModel(showsNicknames: Bool = true) -> HomeViewModel {
        HomeViewModel(
            personRepository: personRepo,
            cadenceRepository: cadenceRepo,
            groupRepository: groupRepo,
            settingsRepository: settingsRepo,
            touchEventRepository: touchRepo,
            nicknameDisplayStore: makeStore(showsNicknames: showsNicknames)
        )
    }

    private func daysAgo(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -days, to: Date())!
    }

    // MARK: - Summary text (pure)

    func testSummary_overdueAndDueSoon() {
        let summary = HomeViewModel.summary(overdueCount: 2, dueSoonCount: 3, nextUp: nil)
        XCTAssertEqual(summary?.headline, "2 people to reach out to")
        XCTAssertEqual(summary?.detail, "3 more coming up soon")
    }

    func testSummary_singleOverdue_usesSingular_andNoDetailWithoutDueSoon() {
        let summary = HomeViewModel.summary(overdueCount: 1, dueSoonCount: 0, nextUp: nil)
        XCTAssertEqual(summary?.headline, "1 person to reach out to")
        XCTAssertNil(summary?.detail)
    }

    func testSummary_singleOverdue_namesThePerson() {
        let summary = HomeViewModel.summary(overdueCount: 1, dueSoonCount: 0, nextUp: nil, soleOverdueName: "Kate")
        XCTAssertEqual(summary?.headline, "Reach out to Kate.")
    }

    func testSummary_singleOverdue_nameEndingInPeriod_hasNoDoublePeriod() {
        let summary = HomeViewModel.summary(overdueCount: 1, dueSoonCount: 0, nextUp: nil, soleOverdueName: "Dr.")
        XCTAssertEqual(summary?.headline, "Reach out to Dr.")
    }

    func testShortName_prefersNickname_thenFirstName() {
        var person = TestFactory.makePerson(name: "Katherine Bell")
        XCTAssertEqual(HomeViewModel.shortName(for: person, showsNicknames: true), "Katherine")
        person.nickname = "Kate"
        XCTAssertEqual(HomeViewModel.shortName(for: person, showsNicknames: true), "Kate")
        person.nickname = "  "
        XCTAssertEqual(HomeViewModel.shortName(for: person, showsNicknames: true), "Katherine")
    }

    func testShortName_settingOff_alwaysFirstName() {
        var person = TestFactory.makePerson(name: "Katherine Bell")
        person.nickname = "Kate"
        XCTAssertEqual(HomeViewModel.shortName(for: person, showsNicknames: false), "Katherine")
    }

    func testSummary_nextUp_usesNicknameWhenOn_fullNameWhenOff() {
        var person = TestFactory.makePerson(name: "Sooner Person", cadenceId: cadenceId, lastTouchAt: daysAgo(1))
        person.nickname = "Soon"
        personRepo.people = [person]
        settingsRepo.settings = nil
        XCTAssertEqual(makeViewModel(showsNicknames: true).summary?.headline, "Next up: Soon, in 6 days")
        XCTAssertEqual(makeViewModel(showsNicknames: false).summary?.headline, "Next up: Sooner Person, in 6 days")
    }

    func testSummary_soleOverdue_usesShortNameRespectingSetting() {
        var person = TestFactory.makePerson(name: "Katherine Bell", cadenceId: cadenceId, lastTouchAt: daysAgo(30))
        person.nickname = "Kate"
        personRepo.people = [person]
        XCTAssertEqual(makeViewModel(showsNicknames: true).summary?.headline, "Reach out to Kate.")
        XCTAssertEqual(makeViewModel(showsNicknames: false).summary?.headline, "Reach out to Katherine.")
    }

    func testSummary_singleOverdueOnViewModel_namesThePerson() {
        personRepo.people = [
            TestFactory.makePerson(name: "Overdue One", cadenceId: cadenceId, lastTouchAt: daysAgo(30))
        ]
        let vm = makeViewModel()
        XCTAssertEqual(vm.summary?.headline, "Reach out to Overdue.")
    }

    func testSummary_onlyDueSoon() {
        let summary = HomeViewModel.summary(overdueCount: 0, dueSoonCount: 1, nextUp: nil)
        XCTAssertEqual(summary?.headline, "1 person coming up soon")
        XCTAssertNil(summary?.detail)
    }

    func testSummary_nobodyDue_showsNextUp() {
        XCTAssertEqual(
            HomeViewModel.summary(overdueCount: 0, dueSoonCount: 0, nextUp: .init(name: "Sample Person", daysUntilDue: 1))?.headline,
            "Next up: Sample Person, tomorrow"
        )
        XCTAssertEqual(
            HomeViewModel.summary(overdueCount: 0, dueSoonCount: 0, nextUp: .init(name: "Sample Person", daysUntilDue: 0))?.headline,
            "Next up: Sample Person, today"
        )
        XCTAssertEqual(
            HomeViewModel.summary(overdueCount: 0, dueSoonCount: 0, nextUp: .init(name: "Sample Person", daysUntilDue: 5))?.headline,
            "Next up: Sample Person, in 5 days"
        )
    }

    func testSummary_nobodyDueAndNoNextUp_isNil() {
        XCTAssertNil(HomeViewModel.summary(overdueCount: 0, dueSoonCount: 0, nextUp: nil))
    }

    // MARK: - Summary on the view model

    func testSummary_reflectsBuckets() {
        personRepo.people = [
            TestFactory.makePerson(name: "Overdue One", cadenceId: cadenceId, lastTouchAt: daysAgo(30)),
            TestFactory.makePerson(name: "Overdue Two", cadenceId: cadenceId, lastTouchAt: daysAgo(20))
        ]
        let vm = makeViewModel()
        XCTAssertEqual(vm.summary?.headline, "2 people to reach out to")
    }

    func testSummary_nextUpPicksSoonestOnTrackPerson() {
        personRepo.people = [
            TestFactory.makePerson(name: "Later Person", cadenceId: cadenceId, lastTouchAt: daysAgo(0)),
            TestFactory.makePerson(name: "Sooner Person", cadenceId: cadenceId, lastTouchAt: daysAgo(1))
        ]
        settingsRepo.settings = nil
        let vm = makeViewModel()
        // Both on track (due in 6 and 7 days); the sooner one is named.
        XCTAssertEqual(vm.overduePeople.count + vm.dueSoonPeople.count, 0)
        XCTAssertEqual(vm.summary?.headline, "Next up: Sooner Person, in 6 days")
    }

    func testSummary_hiddenWhileSearching() {
        personRepo.people = [TestFactory.makePerson(name: "Overdue One", cadenceId: cadenceId, lastTouchAt: daysAgo(30))]
        let vm = makeViewModel()
        vm.searchText = "Over"
        vm.applyFilters()
        XCTAssertNil(vm.summary)
    }

    func testSummary_hiddenWhileFiltering() {
        personRepo.people = [TestFactory.makePerson(name: "Overdue One", cadenceId: cadenceId, lastTouchAt: daysAgo(30))]
        let vm = makeViewModel()
        vm.selectedCadenceId = cadenceId
        vm.applyFilters()
        XCTAssertNil(vm.summary)
    }

    // MARK: - Filter state

    func testIsFilterActive_tracksCadenceAndGroup() {
        let vm = makeViewModel()
        XCTAssertFalse(vm.isFilterActive)
        vm.selectedCadenceId = cadenceId
        XCTAssertTrue(vm.isFilterActive)
        vm.selectedCadenceId = nil
        vm.selectedGroupId = UUID()
        XCTAssertTrue(vm.isFilterActive)
    }

    func testActiveFilterCount_countsEachFilter() {
        let vm = makeViewModel()
        XCTAssertEqual(vm.activeFilterCount, 0)
        vm.selectedCadenceId = cadenceId
        XCTAssertEqual(vm.activeFilterCount, 1)
        vm.selectedGroupId = UUID()
        XCTAssertEqual(vm.activeFilterCount, 2)
    }

    func testClearFilters_resetsBothAndReapplies() {
        let otherCadence = UUID()
        personRepo.people = [
            TestFactory.makePerson(name: "Overdue One", cadenceId: cadenceId, lastTouchAt: daysAgo(30))
        ]
        let vm = makeViewModel()
        vm.selectedCadenceId = otherCadence
        vm.selectedGroupId = UUID()
        vm.applyFilters()
        XCTAssertTrue(vm.overduePeople.isEmpty)

        vm.clearFilters()

        XCTAssertFalse(vm.isFilterActive)
        XCTAssertEqual(vm.overduePeople.count, 1)
    }

    // MARK: - Stable identity

    func testReload_keepsRowIdentity() {
        let person = TestFactory.makePerson(name: "Overdue One", cadenceId: cadenceId, lastTouchAt: daysAgo(30))
        personRepo.people = [person]
        let vm = makeViewModel()
        let before = vm.overduePeople.map(\.id)
        vm.load()
        XCTAssertEqual(vm.overduePeople.map(\.id), before)
        XCTAssertEqual(before, [person.id])
    }

    // MARK: - Swipe to log (#34)

    func testLogTouch_writesEventAndMovesPersonOutOfOverdue() {
        let person = TestFactory.makePerson(name: "Overdue One", cadenceId: cadenceId, lastTouchAt: daysAgo(30))
        personRepo.people = [person]
        let vm = makeViewModel()
        XCTAssertEqual(vm.overduePeople.map(\.id), [person.id])

        let logged = vm.logTouch(for: person.id, method: .call, notes: "Caught up", date: Date(), timeOfDay: nil)

        XCTAssertTrue(logged)
        XCTAssertEqual(touchRepo.savedEvents.count, 1)
        XCTAssertEqual(touchRepo.savedEvents.first?.personId, person.id)
        XCTAssertEqual(touchRepo.savedEvents.first?.method, .call)
        XCTAssertTrue(vm.overduePeople.isEmpty)
        XCTAssertEqual(vm.allGoodPeople.map(\.id), [person.id])
    }

    // MARK: - Log continuity (P38, #474)

    func testHeldReload_savesNowButKeepsTheListUntilReleased() {
        let person = TestFactory.makePerson(name: "Overdue One", cadenceId: cadenceId, lastTouchAt: daysAgo(30))
        personRepo.people = [person]
        let vm = makeViewModel()
        let summaryBefore = vm.summary

        vm.holdReloads()
        XCTAssertTrue(vm.logTouch(for: person.id, method: .call, notes: nil, date: Date(), timeOfDay: nil))
        // The listener for `.personDidChange` reloads too; it is held as well.
        vm.load()

        // The write happened (I2): the event is saved.
        XCTAssertEqual(touchRepo.savedEvents.count, 1)
        // The visible list waits for the sheet to close.
        XCTAssertEqual(vm.overduePeople.map(\.id), [person.id])
        XCTAssertEqual(vm.summary, summaryBefore)
        XCTAssertTrue(vm.hasPendingReload)

        XCTAssertTrue(vm.releaseReloads())
        XCTAssertTrue(vm.overduePeople.isEmpty)
        XCTAssertEqual(vm.allGoodPeople.map(\.id), [person.id])
        XCTAssertFalse(vm.hasPendingReload)
    }

    func testReleaseReloads_withNothingPending_changesNothing() {
        let person = TestFactory.makePerson(name: "Overdue One", cadenceId: cadenceId, lastTouchAt: daysAgo(30))
        personRepo.people = [person]
        let vm = makeViewModel()

        vm.holdReloads()
        XCTAssertFalse(vm.releaseReloads(), "a cancelled sheet has nothing to apply")
        XCTAssertEqual(vm.overduePeople.map(\.id), [person.id])
    }

    func testFailedLog_leavesNothingPending() {
        let vm = makeViewModel()
        vm.holdReloads()
        XCTAssertFalse(vm.logTouch(for: UUID(), method: .text, notes: nil, date: Date(), timeOfDay: nil))
        XCTAssertFalse(vm.hasPendingReload)
        XCTAssertFalse(vm.releaseReloads())
    }

    func testAfterRelease_loadsApplyAtOnceAgain() {
        let person = TestFactory.makePerson(name: "Overdue One", cadenceId: cadenceId, lastTouchAt: daysAgo(30))
        personRepo.people = [person]
        let vm = makeViewModel()
        vm.holdReloads()
        _ = vm.releaseReloads()

        XCTAssertTrue(vm.logTouch(for: person.id, method: .call, notes: nil, date: Date(), timeOfDay: nil))
        XCTAssertTrue(vm.overduePeople.isEmpty, "without a hold, a log reloads at once (bulk, intents)")
    }

    func testLogTouch_unknownPerson_returnsFalse() {
        let vm = makeViewModel()
        XCTAssertFalse(vm.logTouch(for: UUID(), method: .text, notes: nil, date: Date(), timeOfDay: nil))
        XCTAssertTrue(touchRepo.savedEvents.isEmpty)
    }
}
