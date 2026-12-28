//
//  SettingsViewModel.swift
//  KeepInTouch
//
//  Created by Codex on 2/3/26.
//

import Combine
import Contacts
import CoreData
import Foundation
import UserNotifications

@MainActor
final class SettingsViewModel: ObservableObject, ViewModelErrorHandling {
    @Published private(set) var settings: AppSettings
    @Published private(set) var allCadences: [Cadence] = []
    @Published private(set) var cadencesCount: Int = 0
    @Published private(set) var groupsCount: Int = 0
    @Published private(set) var pausedCount: Int = 0
    @Published private(set) var snoozedCount: Int = 0
    @Published var showNotificationsSettingsAlert = false
    /// Last system authorization status read from iOS; nil until the first read.
    @Published private(set) var authorizationStatus: UNAuthorizationStatus?
    /// True while a toggle is waiting on the system permission prompt.
    @Published private var isRequestingAuthorization = false
    private var notificationToggleTaps: [PartialKeyPath<AppSettings>: Int] = [:]
    @Published var pendingNewContacts: [ContactSummary] = []
    @Published var contactAccessDenied = false
    @Published var contactAccessLimited = false
    @Published private(set) var isSyncing = false
    @Published private(set) var isImporting = false
    @Published private(set) var isErasing = false
    /// Stamps or circles (#518). Lives in App Group defaults, not Core Data,
    /// so widgets read it without a fetch.
    @Published private(set) var avatarStyle: AvatarStyle
    /// Nicknames in place of names (#521). App Group defaults, like avatarStyle.
    @Published private(set) var showsNicknames: Bool

    private let coreDataStack: CoreDataStack
    private let settingsRepository: AppSettingsRepository
    private let cadenceRepository: CadenceRepository
    private let groupRepository: GroupRepository
    private let personRepository: PersonRepository
    private let touchEventRepository: TouchEventRepository
    private let notificationCenter: UserNotificationCenterProtocol
    private let avatarStyleStore: AvatarStyleStore
    private let nicknameDisplayStore: NicknameDisplayStore

    private let exportService: DataExportService
    private let importService: DataImportService
    private let contactImportService: ContactImportService
    private let eraseAll: @MainActor () async throws -> Void
    private let writeActivity: StoreWriteActivity
    /// Set by "Erase all data": `settings` is then the erased copy (#536).
    private var isErased = false
    private var eraseObserver: AnyCancellable?

    init(
        coreDataStack: CoreDataStack = .shared,
        settingsRepository: AppSettingsRepository = AppDependencies.shared.settingsRepository,
        cadenceRepository: CadenceRepository = AppDependencies.shared.cadenceRepository,
        groupRepository: GroupRepository = AppDependencies.shared.groupRepository,
        personRepository: PersonRepository = AppDependencies.shared.personRepository,
        touchEventRepository: TouchEventRepository = AppDependencies.shared.touchEventRepository,
        notificationCenter: UserNotificationCenterProtocol = UNUserNotificationCenter.current(),
        avatarStyleStore: AvatarStyleStore = AvatarStyleStore(),
        nicknameDisplayStore: NicknameDisplayStore = NicknameDisplayStore(),
        eraseAll: (@MainActor () async throws -> Void)? = nil,
        writeActivity: StoreWriteActivity = .shared,
        exportFolder: URL = FileManager.default.temporaryDirectory
    ) {
        self.writeActivity = writeActivity
        self.eraseAll = eraseAll ?? { try await EraseAllDataUseCase.live(stack: coreDataStack).execute() }
        self.notificationCenter = notificationCenter
        self.avatarStyleStore = avatarStyleStore
        self.avatarStyle = avatarStyleStore.style
        self.nicknameDisplayStore = nicknameDisplayStore
        self.showsNicknames = nicknameDisplayStore.showsNicknames
        self.settingsRepository = settingsRepository
        self.cadenceRepository = cadenceRepository
        self.groupRepository = groupRepository
        self.personRepository = personRepository
        self.touchEventRepository = touchEventRepository
        self.coreDataStack = coreDataStack

        self.exportService = DataExportService(
            personRepository: personRepository,
            cadenceRepository: cadenceRepository,
            groupRepository: groupRepository,
            touchEventRepository: touchEventRepository,
            folder: exportFolder
        )
        self.importService = DataImportService(
            personRepository: personRepository,
            cadenceRepository: cadenceRepository,
            groupRepository: groupRepository,
            touchEventRepository: touchEventRepository,
            backgroundWorkScheduler: CoreDataBackgroundWorkScheduler(
                contextFactory: { coreDataStack.newBackgroundContext() }
            )
        )
        self.contactImportService = ContactImportService(
            personRepository: personRepository,
            touchEventRepository: touchEventRepository,
            coreDataStack: coreDataStack
        )

        self.settings = Self.stored(in: settingsRepository) ?? AppSettingsDefaults.defaultSettings()
        load()
        eraseObserver = NotificationCenter.default.publisher(for: .dataDidErase).sink { [weak self] _ in
            self?.isErased = true
        }
    }

    convenience init(dependencies: AppDependencies) {
        self.init(
            settingsRepository: dependencies.settingsRepository,
            cadenceRepository: dependencies.cadenceRepository,
            groupRepository: dependencies.groupRepository,
            personRepository: dependencies.personRepository,
            touchEventRepository: dependencies.touchEventRepository
        )
    }

    // MARK: - Settings Management

    func load() {
        settings = Self.stored(in: settingsRepository) ?? AppSettingsDefaults.defaultSettings()
        // `allCadences` is needed downstream (Settings passes it into the
        // cadence manager), so we still materialize the list. `cadencesCount`
        // is derived from it for free.
        allCadences = cadenceRepository.fetchAll()
        cadencesCount = allCadences.count
        // Groups and paused-people counts are display-only — read them via
        // `count(for:)` instead of fetching every row and counting in
        // Swift (audit E9, #317). For typical cellars this is the same
        // value; for large datasets it avoids loading hundreds of
        // managed objects just to render two badges.
        groupsCount = groupRepository.count()
        pausedCount = personRepository.pausedCount()
        snoozedCount = personRepository.snoozedCount(referenceDate: Date())
    }

    /// Live count of tracked, non-demo people for the contact cap. Read at the
    /// moment of an add (not a cached snapshot) so the cap can't be bypassed by
    /// adding contacts after the last `load()`. See #351.
    func liveTrackedCount() -> Int {
        personRepository.trackedCount()
    }

    func setTheme(_ theme: Theme) {
        AnalyticsService.track("settings.theme.changed", parameters: ["theme": theme.rawValue])
        settings.theme = theme
        save()
    }

    func setAvatarStyle(_ style: AvatarStyle) {
        guard style != avatarStyle else { return }
        AnalyticsService.track("settings.avatarStyle.changed", parameters: ["style": style.rawValue])
        avatarStyleStore.style = style
        avatarStyle = style
        WidgetRefresher.reloadAllTimelines()
    }

    func setShowsNicknames(_ enabled: Bool) {
        guard enabled != showsNicknames else { return }
        AnalyticsService.track("settings.showNicknames.toggled", parameters: ["enabled": String(enabled)])
        nicknameDisplayStore.showsNicknames = enabled
        showsNicknames = enabled
        WidgetRefresher.reloadAllTimelines()
        // Notification copy uses the shown name, so the scheduler reschedules.
        NotificationCenter.default.post(name: .settingsDidChange, object: nil)
    }

    // MARK: - Notification Authorization

    /// True when iOS Settings has notifications turned off for the app.
    var notificationsDeniedInSystem: Bool { authorizationStatus == .denied }

    // The toggles show "on" only when the stored preference is on AND iOS will
    // deliver. Before the first status read (nil) and while the permission
    // prompt is up the stored value is trusted, so the switch does not snap off
    // behind the prompt. The stored preference is never rewritten by a status
    // read, so re-enabling in iOS Settings restores the user's choices.
    private var systemAllowsDelivery: Bool {
        guard let status = authorizationStatus else { return true }
        return status.allowsDelivery || (status == .notDetermined && isRequestingAuthorization)
    }
    var effectiveNotificationsEnabled: Bool { settings.notificationsEnabled && systemAllowsDelivery }
    /// The digest is sent only alongside Daily Reminders (the scheduler skips
    /// it when they are off), so it reads off while they are off.
    var effectiveDigestEnabled: Bool { settings.digestEnabled && effectiveNotificationsEnabled }
    var effectiveBirthdayNotificationsEnabled: Bool { settings.birthdayNotificationsEnabled && systemAllowsDelivery }

    /// Reads the live system status (on appear and on return to foreground).
    func refreshAuthorization() async {
        authorizationStatus = await notificationCenter.authorizationStatus()
    }

    /// Single gate for every notification toggle. Shows the system prompt when
    /// status is notDetermined; never prompts when already decided. Returns
    /// whether notifications can be delivered afterwards.
    @discardableResult
    func ensureAuthorized() async -> Bool {
        var status = await notificationCenter.authorizationStatus()
        if status == .notDetermined {
            _ = try? await notificationCenter.requestAuthorization(options: [.alert, .badge, .sound])
            status = await notificationCenter.authorizationStatus()
        }
        authorizationStatus = status
        return status.allowsDelivery
    }

    func setNotificationsEnabled(_ enabled: Bool) async {
        AnalyticsService.track("settings.notifications.toggled", parameters: ["enabled": String(enabled)])
        await setNotificationToggle(enabled, \.notificationsEnabled)
    }

    /// Applies a notification toggle. Turning one on requires permission; when
    /// it is not granted the toggle ends off and the Open Settings alert shows.
    private func setNotificationToggle(
        _ enabled: Bool,
        _ toggle: WritableKeyPath<AppSettings, Bool>
    ) async {
        notificationToggleTaps[toggle, default: 0] += 1
        let tap = notificationToggleTaps[toggle]
        guard enabled else {
            settings[keyPath: toggle] = false
            save()
            return
        }
        // Optimistic in-memory value so the switch doesn't snap back while the
        // system prompt is up; persisted only once the result is known. When
        // permission is not granted the stored preference is left as it was.
        let previous = settings[keyPath: toggle]
        isRequestingAuthorization = true
        defer { isRequestingAuthorization = false }
        settings[keyPath: toggle] = true
        let allowed = await ensureAuthorized()
        // Tapped again meanwhile: the last tap decides.
        guard notificationToggleTaps[toggle] == tap else { return }
        if allowed {
            // Again: a save or reload during the prompt may have put the
            // stored value back, such as people still being added.
            settings[keyPath: toggle] = true
            save()
        } else {
            // Only this field: other settings may have changed during the prompt.
            settings[keyPath: toggle] = previous
            // Another save during the prompt may have stored the optimistic value.
            save()
            showNotificationsSettingsAlert = true
        }
    }

    func setBreachTime(_ time: LocalTime) {
        settings.breachTimeOfDay = time
        save()
    }

    func setDigestEnabled(_ enabled: Bool) async {
        await setNotificationToggle(enabled, \.digestEnabled)
    }

    func setDigestDay(_ day: DayOfWeek) {
        settings.digestDay = day
        save()
    }

    func setDigestTime(_ time: LocalTime) {
        settings.digestTime = time
        save()
    }

    func setNotificationGrouping(_ grouping: NotificationGrouping) {
        settings.notificationGrouping = grouping
        save()
    }

    func setBadgeCountShowDueSoon(_ enabled: Bool) {
        settings.badgeCountShowDueSoon = enabled
        save()
    }

    func setHideContactNamesInNotifications(_ hideNames: Bool) {
        settings.hideContactNamesInNotifications = hideNames
        save()
    }

    func setBirthdayNotificationsEnabled(_ enabled: Bool) async {
        AnalyticsService.track("settings.birthdayNotifications.toggled", parameters: ["enabled": String(enabled)])
        await setNotificationToggle(enabled, \.birthdayNotificationsEnabled)
    }

    func setBirthdayNotificationTime(_ time: LocalTime) {
        settings.birthdayNotificationTime = time
        save()
    }

    func setBirthdayIgnoreSnoozePause(_ enabled: Bool) {
        AnalyticsService.track("settings.birthdayIgnoreSnoozePause.toggled", parameters: ["enabled": String(enabled)])
        settings.birthdayIgnoreSnoozePause = enabled
        save()
    }

    func setAnalyticsEnabled(_ enabled: Bool) {
        let previous = settings
        settings.analyticsEnabled = enabled
        settings.analyticsAnswered = true
        // As in onboarding, only a yes that was saved starts analytics (#570).
        // A no counts either way: `AnalyticsService` remembers it on its own.
        let saved = save()
        if enabled, !saved { settings = previous }
        AnalyticsService.updateEnabled(enabled && saved)
        AnalyticsService.track("settings.analytics.toggled", parameters: ["enabled": String(enabled)])
    }

    func setDemoModeEnabled(_ enabled: Bool) {
        settings.demoModeEnabled = enabled
        save()
        writeActivity.begin()
        Task {
            defer { writeActivity.end() }
            await updateDemoData(enabled)
        }
    }

    // MARK: - Tutorial

    func replayTutorial() {
        // Switch to Home tab BEFORE flipping the flag so the freshly mounted
        // MainTabView inside the WalkthroughHost reads tab 0 from the
        // DeepLinkRouter singleton on its first render — otherwise the
        // walkthrough overlay sits on top of whatever tab the user was on.
        DeepLinkRouter.shared.selectedTab = 0
        settings.tutorialCompleted = false
        // Without a stamped version (a failed save after onboarding), the
        // next settings load would mark the tour as seen again.
        settings.tutorialVersion = WalkthroughCoordinator.currentVersion
        save()
        TutorialTipGate.update(walkthroughCompleted: false)
    }

    func resetFeatureTips() {
        // TipKit's `Tips.resetDatastore()` only works BEFORE `Tips.configure()`
        // (which happens in App.init), so it errors out at runtime with
        // `tipsDatastoreAlreadyConfigured`. Instead, bump the epoch — the next
        // launch reads from a fresh datastore path and TipKit sees no prior
        // display history, so the rule-eligible tips fire again.
        TipsDatastore.bumpEpoch()
        ToastCenter.shared.show("Feature tips will reset the next time you open Keep In Touch.")
    }

    // MARK: - Demo Data

    private func updateDemoData(_ enabled: Bool) async {
        let backgroundContext = coreDataStack.newBackgroundContext()
        await backgroundContext.perform {
            if enabled {
                let seeder = DemoDataSeeder(context: backgroundContext)
                seeder.seedIfNeeded()
            } else {
                DemoDataSeeder(context: backgroundContext).removeAll()
            }
        }
        NotificationCenter.default.post(name: .personDidChange, object: nil)
    }

    // MARK: - Utilities

    func sendTestNotification() async {
        let content = UNMutableNotificationContent()
        content.title = "Test notification"
        content.body = "Keep In Touch test notification."
        content.sound = .default
        content.userInfo = [
            NotificationIdentifier.UserInfoKey.type.rawValue: NotificationIdentifier.UserInfoValue.home.rawValue,
            NotificationIdentifier.UserInfoKey.category.rawValue: NotificationIdentifier.UserInfoValue.test.rawValue
        ]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)
        let request = UNNotificationRequest(identifier: "test_notification", content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            AppLogger.logError(error, category: AppLogger.viewModel, context: "SettingsViewModel.sendTestNotification")
        }
    }

    func resetAllFrequencies() async {
        AnalyticsService.track("freshStart.confirmed")
        writeActivity.begin()
        defer { writeActivity.end() }
        let now = Date()
        let backgroundContext = coreDataStack.newBackgroundContext()
        let saved = await backgroundContext.perform {
            let repo = CoreDataPersonRepository(context: backgroundContext)
            let updated = repo.fetchTracked(includePaused: true).map { $0.resettingClock(at: now) }
            do {
                try repo.batchSave(updated)
                return true
            } catch let error as RepositoryError {
                AppLogger.logError(error, category: AppLogger.viewModel, context: "SettingsViewModel.resetAllFrequencies")
            } catch {
                AppLogger.logError(error, category: AppLogger.viewModel, context: "SettingsViewModel.resetAllFrequencies (unexpected)")
            }
            return false
        }
        // The same words as a failed "Start fresh" on Home (#441, #575).
        guard saved else {
            ToastCenter.shared.showError(.saveFailed("FreshStart"))
            return
        }
        await MainActor.run {
            load()
            NotificationCenter.default.post(name: .personDidChange, object: nil)
        }
    }

    // MARK: - Data Export (delegates to DataExportService)

    static let exportFailure = "Couldn't make the export. Free up some storage and try again."

    /// Empty when the export couldn't be written; the error toast is already up.
    func exportContacts(format: ExportFormat = .json) -> [URL] {
        let urls: [URL] = switch format {
        case .json: exportService.exportJSON()
        case .csv: exportService.exportCSV()
        }
        if urls.isEmpty {
            ToastCenter.shared.showError(AppError(message: Self.exportFailure))
        } else {
            AnalyticsService.track("data.exported", parameters: ["format": format.rawValue])
        }
        return urls
    }

    // MARK: - Data Import (delegates to DataImportService)

    func parseImportFile(url: URL) async -> ImportPreview? {
        await importService.parseImportFile(url: url)
    }

    func executeImport(_ preview: ImportPreview) async -> ImportResult {
        let result = await importService.executeImport(preview)
        if !result.saveFailed {
            AnalyticsService.track("data.imported", parameters: ["count": "\(result.importedPeople.count)"])
        }
        load()
        NotificationCenter.default.post(name: .personDidChange, object: nil)
        return result
    }

    func matchImportedContacts(people: [(id: UUID, displayName: String)]) async -> ContactMatchSummary {
        let results = await importService.fetchContactMatches(people: people)

        guard !results.isEmpty else {
            return ContactMatchSummary(matched: 0, unmatchedPeople: people, total: people.count, matchedNames: [])
        }

        // Persist matches on @MainActor (viewContext must be accessed from main thread)
        var matchedCount = 0
        var matchedNames: [String] = []
        var unmatchedPeople: [(id: UUID, displayName: String)] = []

        for result in results {
            switch result {
            case .matched(let personId, let displayName, let cnIdentifier):
                if var person = personRepository.fetch(id: personId) {
                    person.cnIdentifier = cnIdentifier
                    person.contactUnavailable = false
                    person.modifiedAt = Date()
                    do {
                        try personRepository.save(person)
                        matchedCount += 1
                        matchedNames.append(displayName)
                    } catch {
                        AppLogger.logError(error, category: AppLogger.viewModel, context: "matchImportedContacts.save")
                        unmatchedPeople.append((id: personId, displayName: displayName))
                    }
                } else {
                    unmatchedPeople.append((id: personId, displayName: displayName))
                }
            case .multipleMatches(let personId, let displayName, _):
                unmatchedPeople.append((id: personId, displayName: displayName))
            case .noMatch(let personId, let displayName):
                unmatchedPeople.append((id: personId, displayName: displayName))
            }
        }

        if matchedCount > 0 {
            load()
            NotificationCenter.default.post(name: .personDidChange, object: nil)
        }

        return ContactMatchSummary(
            matched: matchedCount,
            unmatchedPeople: unmatchedPeople,
            total: people.count,
            matchedNames: matchedNames
        )
    }

    /// Returns why the person wasn't linked, or nil once they are (#572).
    func linkContactManually(personId: UUID, cnIdentifier: String) -> String? {
        let failure = "Couldn't save changes. Please try again."
        guard var person = personRepository.fetch(id: personId) else { return failure }
        // One card is one person (I15): the next sync would give both its name.
        if let other = personRepository.otherPerson(linkedTo: cnIdentifier, than: personId) {
            return "Already linked to \(other.displayName)."
        }
        person.cnIdentifier = cnIdentifier
        person.contactUnavailable = false
        person.modifiedAt = Date()
        do {
            try personRepository.save(person)
            NotificationCenter.default.post(name: .personDidChange, object: nil)
            return nil
        } catch {
            AppLogger.logError(error, category: AppLogger.viewModel, context: "linkContactManually")
            return failure
        }
    }

    func performFileImport(_ preview: ImportPreview) async -> (result: ImportResult, matchSummary: ContactMatchSummary?) {
        isImporting = true
        writeActivity.begin()
        defer {
            isImporting = false
            writeActivity.end()
        }
        let result = await executeImport(preview)
        var matchSummary: ContactMatchSummary?
        if !result.importedPeople.isEmpty {
            matchSummary = await matchImportedContacts(people: result.importedPeople)
        }
        return (result, matchSummary)
    }

    // MARK: - Erase All Data (delegates to EraseAllDataUseCase)

    /// Off while this screen imports or checks Contacts. The erase itself waits
    /// for work started anywhere else (`StoreWriteActivity`).
    var canEraseAllData: Bool { !isImporting && !isSyncing && !isErasing }

    /// Removes everything and starts over (#536). The app root rebuilds on
    /// `.dataDidErase`, so there is nothing to reload here.
    func eraseAllData() async {
        guard canEraseAllData else { return }
        isErasing = true
        defer { isErasing = false }
        do {
            try await eraseAll()
            AnalyticsService.track("data.erased")
            AccessibilityAnnouncer.post(SettingsEraseRow.doneAnnouncement)
        } catch {
            AppLogger.logError(error, category: AppLogger.viewModel, context: "SettingsViewModel.eraseAllData")
            ToastCenter.shared.showError(AppError(message: SettingsEraseRow.failure))
        }
    }

    // MARK: - Contact Import (delegates to ContactImportService)

    func findNewContacts() async -> Int {
        isSyncing = true
        let started = Date()
        contactAccessDenied = false
        contactAccessLimited = false

        let fetchResult = await contactImportService.fetchNewContacts()
        contactAccessDenied = fetchResult.accessDenied
        contactAccessLimited = fetchResult.accessLimited
        pendingNewContacts = fetchResult.contacts

        // Ensure minimum visible loading duration for UX
        let elapsed = Date().timeIntervalSince(started)
        if elapsed < 0.6 {
            try? await Task.sleep(for: .seconds(0.6 - elapsed))
        }
        isSyncing = false
        return fetchResult.contacts.count
    }

    @discardableResult
    func importSelectedContacts(_ summaries: [ContactSummary]) async -> Bool {
        await importSelectedContacts(summaries, groupAssignments: [:])
    }

    /// Returns `false`, with the error toast up, when nobody could be saved.
    @discardableResult
    func importSelectedContacts(_ summaries: [ContactSummary], groupAssignments: [String: UUID], lastTouchSelections: [String: LastTouchOption] = [:]) async -> Bool {
        guard !summaries.isEmpty else { return true }
        isImporting = true
        writeActivity.begin()
        defer {
            isImporting = false
            writeActivity.end()
        }

        guard await contactImportService.importSelectedContacts(
            summaries, groupAssignments: groupAssignments, lastTouchSelections: lastTouchSelections
        ) else {
            ToastCenter.shared.showError(.saveFailed("Contacts"))
            return false
        }

        pendingNewContacts = pendingNewContacts.filter { existing in
            !summaries.contains(where: { $0.identifier == existing.identifier })
        }

        // Home, Contacts and Settings each hold their own copy, and this one
        // may predate a change made on another screen (#588).
        if let fresh = Self.stored(in: settingsRepository) { settings = fresh }
        settings.lastContactsSyncAt = Date()
        save()
        load()
        NotificationCenter.default.post(name: .contactsDidSync, object: nil)
        return true
    }

    // MARK: - Private

    /// The stored settings, except that a no to analytics which couldn't be
    /// saved still shows as off, and is stored with the next save.
    private static func stored(in repository: AppSettingsRepository) -> AppSettings? {
        guard var settings = repository.fetch() else { return nil }
        if AnalyticsService.isOptedOut { settings.analyticsEnabled = false }
        return settings
    }

    /// False when nothing was stored.
    @discardableResult
    private func save() -> Bool {
        // A toggle still waiting on the iOS permission prompt would put the
        // old settings back, finished onboarding included.
        guard !isErased else { return false }
        let saved: Void? = handleRepositoryWrite("SettingsViewModel.save", fallback: .saveFailed("Settings")) {
            try settingsRepository.save(settings)
        }
        NotificationCenter.default.post(name: .settingsDidChange, object: nil)
        return saved != nil
    }
}

struct AppSettingsDefaults {
    static func defaultSettings() -> AppSettings {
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
            analyticsEnabled: false,
            hideContactNamesInNotifications: false,
            birthdayNotificationsEnabled: false,
            birthdayNotificationTime: LocalTime(hour: 9, minute: 0),
            birthdayIgnoreSnoozePause: true,
            lastContactsSyncAt: nil,
            onboardingCompleted: false,
            appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        )
    }
}
