//
//  HomeViewModel.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import Combine
import Foundation

@MainActor
final class HomeViewModel: ObservableObject, ViewModelErrorHandling {
    @Published var searchText = ""
    @Published var selectedCadenceId: UUID?
    @Published var selectedGroupId: UUID?

    @Published private(set) var allPeople: [Person] = []
    @Published private(set) var cadences: [Cadence] = []
    @Published private(set) var groups: [Group] = []
    @Published private(set) var settings: AppSettings?

    /// Derived id→entity dictionaries kept in sync with `cadences`/`groups`
    /// in `load()`. Previously HomeView built these inside `body` on every
    /// render, which is wasteful on a 60-FPS hot path with 100+ contacts
    /// (audit E13, #317). The only inputs are `cadences` and `groups`, both
    /// of which are only mutated by `load()`, so rebuilding there is
    /// behavior-preserving — the dicts cannot drift from their source arrays.
    @Published private(set) var cadencesById: [UUID: Cadence] = [:]
    @Published private(set) var groupsById: [UUID: Group] = [:]

    @Published private(set) var overduePeople: [Person] = []
    @Published private(set) var dueSoonPeople: [Person] = []
    @Published private(set) var allGoodPeople: [Person] = []

    /// True when the user has tracked contacts but none are overdue or
    /// due soon: shows the "All caught up" line (#283). Suppressed whenever
    /// the list is narrowed (search, cadence filter, group filter), because
    /// an empty overdue/due-soon list could be a filter artifact while other
    /// people are due (parallels PR #282 for the widget). Also suppressed on
    /// a fresh install (Home shows its empty block), when nobody tracked has a
    /// logged touch yet (#395: nothing has been caught up on), and while the
    /// "Next up" summary is showing, so the two never stack (#382 review).
    var showsAllCaughtUpBanner: Bool {
        summary == nil
            && overduePeople.isEmpty
            && dueSoonPeople.isEmpty
            && allGoodPeople.contains(where: { $0.lastTouchAt != nil })
            && searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && selectedCadenceId == nil
            && selectedGroupId == nil
    }

    /// One-line Home summary (#382). Nil while searching or filtering, and
    /// when nobody is due and nobody has an upcoming due date.
    @Published private(set) var summary: HomeSummary?

    /// True when a frequency or group filter narrows the list (#382). Drives
    /// the filled toolbar filter symbol.
    var isFilterActive: Bool {
        selectedCadenceId != nil || selectedGroupId != nil
    }

    /// The filter line Home shows instead of the headline while a filter
    /// is on (P9): "Showing Monthly, Friend", the frequency then the group.
    /// Nil when no filter is on.
    var filterSummary: String? {
        let names = [
            selectedCadenceId.flatMap { cadencesById[$0]?.name },
            selectedGroupId.flatMap { groupsById[$0]?.name }
        ].compactMap { $0 }
        guard isFilterActive, !names.isEmpty else { return nil }
        return "Showing \(names.joined(separator: ", "))"
    }

    /// Register rows show their groups line only while searching or while a
    /// group filter is on, so a match by group shows why (Q2).
    var showsRowGroups: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || selectedGroupId != nil
    }

    /// How many filters are on, for the filter button's badge (P34).
    var activeFilterCount: Int {
        (selectedCadenceId == nil ? 0 : 1) + (selectedGroupId == nil ? 0 : 1)
    }

    /// Everyone tracked is paused, so Home's sections are empty for that
    /// reason and not because there are no people (#442, I27).
    var isEveryonePaused: Bool {
        !allPeople.isEmpty && allPeople.allSatisfy(\.isPaused)
    }

    @Published private(set) var isRefreshing = false
    /// A reload arrived while held (P38): the log sheet covers the list, so
    /// the visible update waits for it to close.
    private(set) var hasPendingReload = false
    private var isHoldingReloads = false
    @Published var freshStartReason: FreshStartDetector.Reason?

    private let personRepository: PersonRepository
    private let cadenceRepository: CadenceRepository
    private let groupRepository: GroupRepository
    private let settingsRepository: AppSettingsRepository
    private var promptStore: FreshStartPromptStore
    private let nicknameDisplayStore: NicknameDisplayStore
    /// Optional so existing call sites (and tests) that never log from Home
    /// don't touch `AppDependencies.shared`; resolved lazily in `logTouch`.
    private let touchEventRepository: TouchEventRepository?
    private var searchTask: Task<Void, Never>?

    init(
        personRepository: PersonRepository = AppDependencies.shared.personRepository,
        cadenceRepository: CadenceRepository = AppDependencies.shared.cadenceRepository,
        groupRepository: GroupRepository = AppDependencies.shared.groupRepository,
        settingsRepository: AppSettingsRepository = AppDependencies.shared.settingsRepository,
        promptStore: FreshStartPromptStore = FreshStartPromptStore(),
        touchEventRepository: TouchEventRepository? = nil,
        nicknameDisplayStore: NicknameDisplayStore = NicknameDisplayStore()
    ) {
        self.nicknameDisplayStore = nicknameDisplayStore
        self.personRepository = personRepository
        self.cadenceRepository = cadenceRepository
        self.groupRepository = groupRepository
        self.settingsRepository = settingsRepository
        self.promptStore = promptStore
        self.touchEventRepository = touchEventRepository
        load()
    }

    convenience init(dependencies: AppDependencies) {
        self.init(
            personRepository: dependencies.personRepository,
            cadenceRepository: dependencies.cadenceRepository,
            groupRepository: dependencies.groupRepository,
            settingsRepository: dependencies.settingsRepository,
            touchEventRepository: dependencies.touchEventRepository
        )
    }

    func load() {
        if isHoldingReloads {
            hasPendingReload = true
            return
        }
        settings = settingsRepository.fetch()
        cadences = cadenceRepository.fetchAll()
        groups = groupRepository.fetchAll()
        allPeople = personRepository.fetchTracked(includePaused: true)

        // Rebuild derived id→entity dicts whenever their inputs change.
        // `cadences`/`groups` are only mutated here, so this is the
        // single sync point (audit E13, #317).
        cadencesById = Dictionary(uniqueKeysWithValues: cadences.map { ($0.id, $0) })
        groupsById = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0) })
        // Nobody can match a deleted group or frequency, and the filter menu
        // no longer lists it (#579).
        if let id = selectedGroupId, groupsById[id] == nil { selectedGroupId = nil }
        if let id = selectedCadenceId, cadencesById[id] == nil { selectedCadenceId = nil }

        // Row identity is the Person id, so a reload keeps the List's
        // scroll position (#382 removed the refreshToken rebuild).
        applyFilters()
    }

    /// P38: from the moment Home's log sheet saves until it closes, reloads
    /// wait, so the user sees the row move and the count change. The write,
    /// toast and haptic keep their timing (I2).
    func holdReloads() {
        isHoldingReloads = true
    }

    /// Ends the hold and applies a waiting reload. Returns true when one ran,
    /// so the caller can animate it.
    @discardableResult
    func releaseReloads() -> Bool {
        isHoldingReloads = false
        guard hasPendingReload else { return false }
        hasPendingReload = false
        load()
        return true
    }

    func updateSearchText(_ text: String) {
        searchText = text
        searchTask?.cancel()
        // Nothing to wait for once the search is cleared. Waiting left the
        // empty results up, which read as "No people yet" (#593).
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            applyFilters()
            return
        }
        searchTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard let self, !Task.isCancelled else { return }
            AnalyticsService.track("search.used")
            await MainActor.run {
                self.applyFilters()
            }
        }
    }

    func refreshFromContacts() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        // Delegate to the shared sync service so pull-to-refresh stays in sync
        // with foreground sync: display name, initials, birthday, and
        // contactUnavailable are all handled in one place.
        // syncExistingContacts() posts .contactsDidSync on the MainActor when
        // done; HomeView observes it and calls load() — no explicit reload needed.
        // viewContext.automaticallyMergesChangesFromParent ensures the context
        // is up to date before the notification fires.
        await ContactsSyncService.syncExistingContacts()
    }

    func applyFilters() {
        let filtered = Self.filterPeople(
            people: allPeople,
            cadences: cadences,
            groups: groups,
            selectedCadenceId: selectedCadenceId,
            selectedGroupId: selectedGroupId,
            searchText: searchText
        )

        // Single source of truth: route all three buckets through
        // PersonStatusService.partition so the "All Good" bucket can't
        // silently diverge from Overdue/Due Soon (audit R5, #310).
        let service = PersonStatusService(referenceDate: Date())
        let buckets = service.partition(filtered, cadences: cadences)

        overduePeople = buckets.overdue
        dueSoonPeople = buckets.dueSoon
        allGoodPeople = buckets.onTrack

        updateSummary()
        evaluateFreshStartPrompt()
    }

    static func filterPeople(
        people: [Person],
        cadences: [Cadence],
        groups: [Group],
        selectedCadenceId: UUID?,
        selectedGroupId: UUID?,
        searchText: String
    ) -> [Person] {
        let searchLower = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let groupNameById = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0.name.lowercased()) })

        return people.filter { person in
            if let cadenceId = selectedCadenceId, person.cadenceId != cadenceId { return false }
            if let groupId = selectedGroupId, !person.groupIds.contains(groupId) { return false }

            if searchLower.isEmpty { return true }

            let nameMatch = person.displayName.lowercased().contains(searchLower)
            let nicknameMatch = person.nickname?.lowercased().contains(searchLower) ?? false
            let groupMatch = person.groupIds
                .compactMap { groupNameById[$0] }
                .contains { $0.contains(searchLower) }

            return nameMatch || nicknameMatch || groupMatch
        }
    }

    // MARK: - Filters (#382)

    func clearFilters() {
        selectedCadenceId = nil
        selectedGroupId = nil
        applyFilters()
    }

    // MARK: - Swipe to log (#34)

    /// Logs one connection for `personId` from Home's swipe or context
    /// menu, through the same use case as bulk log (newest-wins headline).
    /// Returns false when the person no longer exists or the write fails.
    @discardableResult
    func logTouch(for personId: UUID, method: TouchMethod, notes: String?, date: Date, timeOfDay: TimeOfDay?) -> Bool {
        let useCase = BulkLogTouchUseCase(
            personRepository: personRepository,
            touchEventRepository: touchEventRepository ?? AppDependencies.shared.touchEventRepository
        )
        do {
            let result = try useCase.execute(
                personIds: [personId],
                method: method,
                notes: notes,
                date: date,
                timeOfDay: timeOfDay
            )
            guard result.touchEventsWritten > 0 else { return false }
            AnalyticsService.track("connection.logged", parameters: ["method": method.rawValue, "source": "home"])
            load()
            NotificationCenter.default.post(name: .personDidChange, object: personId)
            return true
        } catch {
            AppLogger.logError(error, category: AppLogger.viewModel, context: "HomeViewModel.logTouch")
            return false
        }
    }

    // MARK: - Summary (#382)

    struct HomeSummary: Equatable {
        let headline: String
        let detail: String?
    }

    struct NextUp: Equatable {
        let name: String
        let daysUntilDue: Int
    }

    /// Pure text rule for the Home summary line. Counts carry no color; the
    /// headline names the work, the detail the next wave.
    /// - Parameter soleOverdueName: the one past-due person's short name
    ///   ("Reach out to Kate."); used only when `overdueCount` is 1.
    static func summary(overdueCount: Int, dueSoonCount: Int, nextUp: NextUp?, soleOverdueName: String? = nil) -> HomeSummary? {
        func people(_ n: Int) -> String { n == 1 ? "1 person" : "\(n) people" }
        if overdueCount > 0 {
            let headline: String
            if overdueCount == 1, let who = soleOverdueName {
                headline = who.hasSuffix(".") ? "Reach out to \(who)" : "Reach out to \(who)."
            } else {
                headline = "\(people(overdueCount)) to reach out to"
            }
            return HomeSummary(
                headline: headline,
                detail: dueSoonCount > 0 ? "\(dueSoonCount) more coming up soon" : nil
            )
        }
        if dueSoonCount > 0 {
            return HomeSummary(headline: "\(people(dueSoonCount)) coming up soon", detail: nil)
        }
        guard let nextUp else { return nil }
        let when: String
        switch nextUp.daysUntilDue {
        case ...0: when = "today"
        case 1: when = "tomorrow"
        default: when = "in \(nextUp.daysUntilDue) days"
        }
        return HomeSummary(headline: "Next up: \(nextUp.name), \(when)", detail: nil)
    }

    private func updateSummary() {
        let isSearching = !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard !isSearching && !isFilterActive else {
            summary = nil
            return
        }
        let showsNicknames = nicknameDisplayStore.showsNicknames
        var nextUp: NextUp?
        if overduePeople.isEmpty && dueSoonPeople.isEmpty {
            let now = Date()
            let service = PersonStatusService(referenceDate: now)
            // With everyone snoozed there is nothing to name. Otherwise a
            // snooze that ends first is next, matching the "Later" order.
            if allGoodPeople.contains(where: { !$0.isSnoozed(at: now) }) {
                nextUp = allGoodPeople
                    .compactMap { person -> NextUp? in
                        guard let days = service.daysUntilAttention(for: person, cadencesById: cadencesById) else { return nil }
                        return NextUp(name: person.shownName(showsNicknames: showsNicknames), daysUntilDue: days)
                    }
                    .min { $0.daysUntilDue < $1.daysUntilDue }
            }
        }
        summary = Self.summary(
            overdueCount: overduePeople.count,
            dueSoonCount: dueSoonPeople.count,
            nextUp: nextUp,
            soleOverdueName: overduePeople.count == 1 ? overduePeople.first.map { Self.shortName(for: $0, showsNicknames: showsNicknames) } : nil
        )
    }

    /// The nickname when the setting is on and one is set, otherwise the first name.
    static func shortName(for person: Person, showsNicknames: Bool) -> String {
        person.shortName(showsNicknames: showsNicknames)
    }

    // MARK: - Fresh Start Prompt

    func recordAppOpen() {
        promptStore.recordAppOpen()
    }

    func dismissFreshStartPrompt() {
        promptStore.recordDismissal()
        freshStartReason = nil
    }

    /// Resets every tracked person's clock. Returns whether the write landed.
    /// On failure the error toast shows, no 30-day hold is recorded and the
    /// prompt stays up, so the person can retry or choose "Not now" (#441).
    @discardableResult
    func executeFreshStart() async -> Bool {
        let now = Date()
        let updated = personRepository.fetchTracked(includePaused: true).map { $0.resettingClock(at: now) }
        let saved = handleRepositoryWrite("HomeViewModel.executeFreshStart", fallback: .saveFailed("FreshStart")) {
            try personRepository.batchSave(updated)
        } != nil
        guard saved else { return false }

        promptStore.recordDismissal()
        freshStartReason = nil
        load()
        NotificationCenter.default.post(name: .personDidChange, object: nil)
        return true
    }

    private func evaluateFreshStartPrompt() {
        let tracked = allPeople.filter { !$0.isDemoData }
        let overdueNonDemo = overduePeople.filter { !$0.isDemoData }

        let detector = FreshStartDetector()
        let input = FreshStartDetector.Input(
            trackedCount: tracked.count,
            overdueCount: overdueNonDemo.count,
            lastAppOpenedAt: promptStore.lastAppOpenedAt,
            lastDismissedAt: promptStore.lastDismissedAt,
            referenceDate: Date()
        )

        switch detector.evaluate(input) {
        case .showPrompt(let reason):
            freshStartReason = reason
        case .doNotShow:
            freshStartReason = nil
        }
    }
}
