//
//  HomeViewModelTests.swift
//  KeepInTouchTests
//
//  Created by Codex on 2/2/26.
//

import XCTest
@testable import StayInTouch

@MainActor
final class HomeViewModelTests: XCTestCase {
    func testFilterMatchesNameAndGroup() {
        let cadenceId = UUID()
        let groupId = UUID()

        let people = [
            makePerson(name: "Sarah Chen", cadenceId: cadenceId, groupIds: [groupId]),
            makePerson(name: "Mike", cadenceId: cadenceId, groupIds: [])
        ]
        let groups = [Group(id: groupId, name: "Work", colorHex: "#0A84FF", sortOrder: 0, createdAt: Date(), modifiedAt: Date())]

        let filtered = HomeViewModel.filterPeople(
            people: people,
            cadences: [makeCadence(id: cadenceId)],
            groups: groups,
            selectedCadenceId: nil,
            selectedGroupId: nil,
            searchText: "work"
        )

        XCTAssertEqual(filtered.count, 1)
        XCTAssertEqual(filtered.first?.displayName, "Sarah Chen")
    }

    func testRefreshFromContacts_setsIsRefreshingFalseAfterCompletion() async {
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: []),
            cadenceRepository: InMemoryCadenceRepository(cadences: []),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        XCTAssertFalse(vm.isRefreshing, "isRefreshing should start false")

        await vm.refreshFromContacts()

        XCTAssertFalse(vm.isRefreshing, "isRefreshing should be false after refresh completes")
    }

    func testFilterByCadence() {
        let cadenceA = UUID()
        let cadenceB = UUID()
        let people = [
            makePerson(name: "A", cadenceId: cadenceA, groupIds: []),
            makePerson(name: "B", cadenceId: cadenceB, groupIds: [])
        ]

        let filtered = HomeViewModel.filterPeople(
            people: people,
            cadences: [makeCadence(id: cadenceA), makeCadence(id: cadenceB)],
            groups: [],
            selectedCadenceId: cadenceA,
            selectedGroupId: nil,
            searchText: ""
        )

        XCTAssertEqual(filtered.count, 1)
        XCTAssertEqual(filtered.first?.displayName, "A")
    }

    // MARK: - Nickname Search Tests (#275)

    func testFilterMatchesNickname() {
        let cadenceId = UUID()
        let people = [
            makePerson(name: "Robert Johnson", nickname: "Bobby", cadenceId: cadenceId, groupIds: []),
            makePerson(name: "Alice Smith", cadenceId: cadenceId, groupIds: [])
        ]

        let filtered = HomeViewModel.filterPeople(
            people: people,
            cadences: [makeCadence(id: cadenceId)],
            groups: [],
            selectedCadenceId: nil,
            selectedGroupId: nil,
            searchText: "Bobby"
        )

        XCTAssertEqual(filtered.count, 1)
        XCTAssertEqual(filtered.first?.displayName, "Robert Johnson")
    }

    func testFilterDoesNotMatchWhenNicknameIsNil() {
        let cadenceId = UUID()
        let people = [
            makePerson(name: "Robert Johnson", cadenceId: cadenceId, groupIds: [])
        ]

        let filtered = HomeViewModel.filterPeople(
            people: people,
            cadences: [makeCadence(id: cadenceId)],
            groups: [],
            selectedCadenceId: nil,
            selectedGroupId: nil,
            searchText: "Bobby"
        )

        XCTAssertEqual(filtered.count, 0)
    }

    func testFilterDoesNotMatchEmptyNickname() {
        let cadenceId = UUID()
        let people = [
            makePerson(name: "Robert Johnson", nickname: "", cadenceId: cadenceId, groupIds: [])
        ]

        let filtered = HomeViewModel.filterPeople(
            people: people,
            cadences: [makeCadence(id: cadenceId)],
            groups: [],
            selectedCadenceId: nil,
            selectedGroupId: nil,
            searchText: "Bobby"
        )

        XCTAssertEqual(filtered.count, 0)
    }

    func testFilterMatchesDisplayNameWhenNicknameAlsoPresent() {
        let cadenceId = UUID()
        let people = [
            makePerson(name: "Robert Johnson", nickname: "Bobby", cadenceId: cadenceId, groupIds: [])
        ]

        let filtered = HomeViewModel.filterPeople(
            people: people,
            cadences: [makeCadence(id: cadenceId)],
            groups: [],
            selectedCadenceId: nil,
            selectedGroupId: nil,
            searchText: "Robert"
        )

        XCTAssertEqual(filtered.count, 1)
    }

    // MARK: - #283: All Caught Up banner

    func testShowsAllCaughtUpBanner_freshInstall_false() {
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: []),
            cadenceRepository: InMemoryCadenceRepository(cadences: []),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        XCTAssertFalse(vm.showsAllCaughtUpBanner, "Should not show the banner on a fresh install — use EmptyStateView instead")
    }

    func testShowsAllCaughtUpBanner_nextUpSummaryShowing_false() {
        let cadenceId = UUID()
        let recent = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: [
                makePerson(name: "Alice", cadenceId: cadenceId, groupIds: [], lastTouchAt: recent)
            ]),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        XCTAssertNotNil(vm.summary, "All on track still yields a Next up summary")
        XCTAssertFalse(vm.showsAllCaughtUpBanner, "The Next up summary replaces the banner so the two never stack")
    }

    func testSummary_nextUpIsASnoozeEndingBeforeAnyDueDate() {
        let cadenceId = UUID()
        let day: (Int) -> Date = { Calendar.current.date(byAdding: .day, value: $0, to: Date())! }
        var snoozed = makePerson(name: "Alice", cadenceId: cadenceId, groupIds: [], lastTouchAt: day(-60))
        snoozed.snoozedUntil = day(1)
        let notSnoozed = makePerson(name: "Bob", cadenceId: cadenceId, groupIds: [], lastTouchAt: day(-1))
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: [snoozed, notSnoozed]),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        XCTAssertEqual(vm.summary?.headline, "Next up: Alice, tomorrow")
    }

    func testShowsAllCaughtUpBanner_noSummary_true() {
        let cadenceId = UUID()
        let recent = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        var snoozed = makePerson(name: "Alice", cadenceId: cadenceId, groupIds: [], lastTouchAt: recent)
        snoozed.snoozedUntil = Calendar.current.date(byAdding: .day, value: 3, to: Date())
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: [snoozed]),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        XCTAssertNil(vm.summary)
        XCTAssertTrue(vm.showsAllCaughtUpBanner, "With no summary, the banner is the only caught-up line")
    }

    func testShowsAllCaughtUpBanner_onlyNeverContactedPeople_false() {
        let cadenceId = UUID()
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: [
                makePerson(name: "Alice", cadenceId: cadenceId, groupIds: [], lastTouchAt: nil)
            ]),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        XCTAssertFalse(vm.showsAllCaughtUpBanner, "No celebration when nobody has a logged touch")
    }

    func testShowsAllCaughtUpBanner_oneNeverContactedOneLogged_true() {
        let cadenceId = UUID()
        let recent = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        // Both snoozed so no Next up summary competes with the banner.
        var never = makePerson(name: "Alice", cadenceId: cadenceId, groupIds: [], lastTouchAt: nil)
        never.snoozedUntil = Calendar.current.date(byAdding: .day, value: 3, to: Date())
        var logged = makePerson(name: "Bob", cadenceId: cadenceId, groupIds: [], lastTouchAt: recent)
        logged.snoozedUntil = Calendar.current.date(byAdding: .day, value: 3, to: Date())
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: [
                never,
                logged
            ]),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        XCTAssertTrue(vm.showsAllCaughtUpBanner, "At least one tracked person with a real lastTouchAt keeps the banner")
    }

    func testShowsAllCaughtUpBanner_hasOverdue_false() {
        let cadenceId = UUID()
        let old = Calendar.current.date(byAdding: .day, value: -30, to: Date())!
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: [
                makePerson(name: "Overdue", cadenceId: cadenceId, groupIds: [], lastTouchAt: old)
            ]),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        XCTAssertFalse(vm.showsAllCaughtUpBanner)
    }

    func testShowsAllCaughtUpBanner_duringSearch_false() {
        let cadenceId = UUID()
        let recent = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: [
                makePerson(name: "Alice", cadenceId: cadenceId, groupIds: [], lastTouchAt: recent)
            ]),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        vm.searchText = "zzz-no-match"
        vm.applyFilters()
        XCTAssertFalse(vm.showsAllCaughtUpBanner, "Search suppresses the banner — empty sections could be a filter artifact")
    }

    func testShowsAllCaughtUpBanner_cadenceFilterActive_false() {
        // All contacts visible in the current cadence filter are on-track,
        // but other cadences might have overdue people. Banner must stay
        // hidden so "All caught up" isn't shown while the
        // list is narrowed (parallels PR #282 widget filter bug).
        let cadenceId = UUID()
        let recent = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: [
                makePerson(name: "Alice", cadenceId: cadenceId, groupIds: [], lastTouchAt: recent)
            ]),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        vm.selectedCadenceId = cadenceId
        vm.applyFilters()
        XCTAssertFalse(vm.showsAllCaughtUpBanner, "Cadence filter suppresses the banner")
    }

    func testShowsAllCaughtUpBanner_groupFilterActive_false() {
        let cadenceId = UUID()
        let groupId = UUID()
        let recent = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: [
                makePerson(name: "Alice", cadenceId: cadenceId, groupIds: [groupId], lastTouchAt: recent)
            ]),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        vm.selectedGroupId = groupId
        vm.applyFilters()
        XCTAssertFalse(vm.showsAllCaughtUpBanner, "Group filter suppresses the banner")
    }

    func testShowsAllCaughtUpBanner_whitespaceOnlySearch_true() {
        let cadenceId = UUID()
        let recent = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        // Snoozed so no Next up summary competes with the banner.
        var alice = makePerson(name: "Alice", cadenceId: cadenceId, groupIds: [], lastTouchAt: recent)
        alice.snoozedUntil = Calendar.current.date(byAdding: .day, value: 3, to: Date())
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: [alice]),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        vm.searchText = "   "
        vm.applyFilters()
        XCTAssertTrue(vm.showsAllCaughtUpBanner, "Whitespace-only search should be treated as no search")
    }

    // MARK: - Helpers

    private func makePerson(name: String, nickname: String? = nil, cadenceId: UUID, groupIds: [UUID], lastTouchAt: Date? = nil) -> Person {
        Person(
            identity: Person.Identity(
                id: UUID(),
                displayName: name,
                nickname: nickname,
                initials: String(name.prefix(2)),
                avatarColor: "#FF6B6B"
            ),
            cadenceId: cadenceId,
            groupIds: groupIds,
            isPaused: false,
            isTracked: true,
            touchState: Person.TouchState(lastTouchAt: lastTouchAt, cadenceAddedAt: Date()),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: Date(), modifiedAt: Date(), sortOrder: 0)
        )
    }

    private func makeCadence(id: UUID) -> Cadence {
        Cadence(
            id: id,
            name: "Weekly",
            frequencyDays: 7,
            warningDays: 2,
            colorHex: nil,
            isDefault: true,
            sortOrder: 0,
            createdAt: Date(),
            modifiedAt: Date()
        )
    }

    private struct InMemoryPersonRepository: PersonRepository {
        let people: [Person]
        func fetch(id: UUID) -> Person? { people.first { $0.id == id } }
        func fetchAll() -> [Person] { people }
        func fetchTracked(includePaused: Bool) -> [Person] {
            people.filter { $0.isTracked && (includePaused || !$0.isPaused) }
        }
        func fetchByCadence(id: UUID, includePaused: Bool) -> [Person] {
            fetchTracked(includePaused: includePaused).filter { $0.cadenceId == id }
        }
        func fetchByGroup(id: UUID, includePaused: Bool) -> [Person] {
            fetchTracked(includePaused: includePaused).filter { $0.groupIds.contains(id) }
        }
        func searchByName(_ query: String, includePaused: Bool) -> [Person] {
            fetchTracked(includePaused: includePaused).filter { $0.displayName.localizedCaseInsensitiveContains(query) }
        }
        func save(_ person: Person) throws {}
        func batchSave(_ persons: [Person]) throws {}
        func delete(id: UUID) throws {}
        func pausedCount() -> Int { people.filter { $0.isTracked && $0.isPaused }.count }
        func snoozedCount(referenceDate: Date) -> Int { people.filter { $0.isTracked && ($0.snoozedUntil.map { $0 > referenceDate } ?? false) }.count }
        func trackedCount() -> Int { people.filter { $0.isTracked && !$0.isDemoData }.count }
    }

    private struct InMemoryCadenceRepository: CadenceRepository {
        let cadences: [Cadence]
        func fetch(id: UUID) -> Cadence? { cadences.first { $0.id == id } }
        func fetchAll() -> [Cadence] { cadences }
        func fetchDefaultCadences() -> [Cadence] { cadences.filter { $0.isDefault } }
        func save(_ cadence: Cadence) throws {}
        func batchSave(_ cadences: [Cadence]) throws {}
        func delete(id: UUID) throws {}
    }

    private struct InMemoryGroupRepository: GroupRepository {
        let groups: [Group]
        func fetch(id: UUID) -> Group? { groups.first { $0.id == id } }
        func fetchAll() -> [Group] { groups }
        func save(_ group: Group) throws {}
        func batchSave(_ groups: [Group]) throws {}
        func delete(id: UUID) throws {}
        func count() -> Int { groups.count }
    }

    private struct InMemorySettingsRepository: AppSettingsRepository {
        func fetch() -> AppSettings? {
            AppSettings(
                id: AppSettings.singletonId,
                theme: .light,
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
                onboardingCompleted: false,
                appVersion: ""
            )
        }
        func save(_ settings: AppSettings) throws {}
    }

    // MARK: - Everyone paused (#442, B3)

    func testIsEveryonePaused_trueWhenEveryTrackedPersonIsPaused() {
        let cadenceId = UUID()
        let people = [
            TestFactory.makePerson(name: "Ann", cadenceId: cadenceId, isPaused: true),
            TestFactory.makePerson(name: "Ben", cadenceId: cadenceId, isPaused: true)
        ]
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: people),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        XCTAssertTrue(vm.isEveryonePaused)
    }

    func testIsEveryonePaused_falseWithNoPeopleOrAnyoneActive() {
        let cadenceId = UUID()
        let empty = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: []),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        XCTAssertFalse(empty.isEveryonePaused, "No people at all is \"No people yet\", not paused")

        let mixed = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: [
                TestFactory.makePerson(name: "Ann", cadenceId: cadenceId, isPaused: true),
                TestFactory.makePerson(name: "Ben", cadenceId: cadenceId)
            ]),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        XCTAssertFalse(mixed.isEveryonePaused)
    }
    // MARK: - Filter line and groups line (P9, P10)

    private func makeFilterViewModel() -> (HomeViewModel, cadenceId: UUID, groupId: UUID) {
        let cadenceId = UUID()
        let groupId = UUID()
        let now = Date()
        let cadence = Cadence(id: cadenceId, name: "Monthly", frequencyDays: 30, warningDays: 5, colorHex: nil,
                              isDefault: true, sortOrder: 0, createdAt: now, modifiedAt: now)
        let group = Group(id: groupId, name: "Friend", colorHex: "#0A84FF", sortOrder: 0, createdAt: now, modifiedAt: now)
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: [
                makePerson(name: "Kate", cadenceId: cadenceId, groupIds: [groupId])
            ]),
            cadenceRepository: InMemoryCadenceRepository(cadences: [cadence]),
            groupRepository: InMemoryGroupRepository(groups: [group]),
            settingsRepository: InMemorySettingsRepository()
        )
        return (vm, cadenceId, groupId)
    }

    func testFilterSummary_nilWithNoFilter() {
        let (vm, _, _) = makeFilterViewModel()
        XCTAssertNil(vm.filterSummary)
    }

    func testFilterSummary_cadenceOnly() {
        let (vm, cadenceId, _) = makeFilterViewModel()
        vm.selectedCadenceId = cadenceId
        XCTAssertEqual(vm.filterSummary, "Showing Monthly")
    }

    func testFilterSummary_groupOnly() {
        let (vm, _, groupId) = makeFilterViewModel()
        vm.selectedGroupId = groupId
        XCTAssertEqual(vm.filterSummary, "Showing Friend")
    }

    func testFilterSummary_cadenceThenGroup() {
        let (vm, cadenceId, groupId) = makeFilterViewModel()
        vm.selectedCadenceId = cadenceId
        vm.selectedGroupId = groupId
        XCTAssertEqual(vm.filterSummary, "Showing Monthly, Friend")
    }

    /// #593: waiting to bring the list back flashed "No people yet".
    func testClearingASearchShowsPeopleAtOnce() async throws {
        let cadenceId = UUID()
        let vm = HomeViewModel(
            personRepository: InMemoryPersonRepository(people: [makePerson(name: "Sam", cadenceId: cadenceId, groupIds: [])]),
            cadenceRepository: InMemoryCadenceRepository(cadences: [makeCadence(id: cadenceId)]),
            groupRepository: InMemoryGroupRepository(groups: []),
            settingsRepository: InMemorySettingsRepository()
        )
        func listed() -> Int { vm.overduePeople.count + vm.dueSoonPeople.count + vm.allGoodPeople.count }
        XCTAssertEqual(listed(), 1)

        vm.updateSearchText("zzzz")
        XCTAssertEqual(listed(), 1, "typing still waits")
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertEqual(listed(), 0)

        vm.updateSearchText("")
        XCTAssertEqual(listed(), 1)
    }

    func testShowsRowGroups_whileSearchingOrFilteringByGroup() {
        let (vm, cadenceId, groupId) = makeFilterViewModel()
        XCTAssertFalse(vm.showsRowGroups)

        vm.selectedCadenceId = cadenceId
        XCTAssertFalse(vm.showsRowGroups, "A frequency filter alone doesn't explain a match by group")

        vm.selectedGroupId = groupId
        XCTAssertTrue(vm.showsRowGroups)

        vm.clearFilters()
        vm.searchText = "friend"
        XCTAssertTrue(vm.showsRowGroups)

        vm.searchText = "   "
        XCTAssertFalse(vm.showsRowGroups)
    }
}
