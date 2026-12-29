//
//  OnboardingViewModel.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import Combine
import Contacts
import CoreData
import Foundation
import SwiftUI
import UIKit
import UserNotifications

@MainActor
final class OnboardingViewModel: ObservableObject, ViewModelErrorHandling {
    enum Step: Hashable {
        case welcome
        case contactsPermission
        case contactsRequired
        case contactPicker
        case groupAssignment
        case lastTouchSeeding
        case analyticsConsent
        case notificationsPermission
    }

    @Published var isLoading = true
    @Published var isOnboardingCompleted = false
    @Published var isCompleting = false
    @Published var isImporting = false

    /// First screen of the navigation stack. Welcome until contacts are
    /// imported; then the step after the import, so back can never return to the
    /// pre-import steps and re-run the import.
    @Published private(set) var rootStep: Step = .welcome
    /// Steps pushed on top of `rootStep`, bound to the `NavigationStack`.
    @Published private(set) var path: [Step] = []

    /// The screen on top of the stack.
    var step: Step { path.last ?? rootStep }

    var canGoBack: Bool { !path.isEmpty && !isImporting && !isCompleting }

    var showsProgress: Bool { step != .welcome }

    var progressFraction: Double {
        if isCompleting { return 1.0 }
        switch step {
        case .welcome:                 return 0
        case .contactsPermission:      return 0.15
        case .contactsRequired:        return 0.3
        case .contactPicker:           return 0.3
        case .groupAssignment:         return 0.5
        case .lastTouchSeeding:        return 0.7
        case .analyticsConsent:        return 0.8
        case .notificationsPermission: return 0.85
        }
    }

    @Published var contacts: [ContactSummary] = []
    @Published var selectedContactIds: Set<String> = []
    @Published var searchText = ""
    @Published var useDemoData = false

    /// Set by the picker from `PurchaseManager`. Pro removes the free cap.
    @Published var isPro = false {
        didSet { if isPro { showsCapNotice = false } }
    }
    /// True after a free user tried to pick one person past the cap; the
    /// picker shows an inline explanation with a way to Pro.
    @Published private(set) var showsCapNotice = false

    @Published var cadences: [Cadence] = []
    @Published var selectedCadenceId: UUID?
    @Published var contactGroupSelections: [String: UUID] = [:]
    @Published var contactLastTouchSelections: [String: LastTouchOption] = [:]

    /// Contacts authorization as last read. Published so the Contacts
    /// Required screen swaps "Allow access" for "Open Settings" after a denial.
    @Published private(set) var contactsStatus: CNAuthorizationStatus
    /// True once notification permission was granted; the finish moment
    /// (checkmark and success haptic) only celebrates a grant.
    @Published private(set) var notificationsGranted = false

    private let coreDataStack: CoreDataStack
    private let personRepository: PersonRepository
    private let cadenceRepository: CadenceRepository
    private let settingsRepository: AppSettingsRepository
    private let contactImportService: ContactImportService
    private let contactsAuthorizationStatus: () -> CNAuthorizationStatus
    private let requestContactsAccess: @Sendable () async -> Bool
    private let fetchContacts: @Sendable () -> [ContactSummary]
    /// True while a Contacts request and load are running, so a second tap
    /// cannot run them again and push a second picker.
    private var isRequestingContacts = false
    private let announce: @MainActor (String) -> Void

    private var settings: AppSettings?
    /// One serial queue for seeding and removing sample data, so a removal
    /// can never overtake the seed it is undoing.
    private lazy var demoContext = coreDataStack.newBackgroundContext()
    /// Set once the picked people are persisted. `start()` must not rewind
    /// the flow after that, or the import could run a second time.
    private var hasImported = false

    init(
        coreDataStack: CoreDataStack = .shared,
        personRepository: PersonRepository? = nil,
        cadenceRepository: CadenceRepository? = nil,
        touchEventRepository: TouchEventRepository? = nil,
        settingsRepository: AppSettingsRepository? = nil,
        contactsAuthorizationStatus: @escaping () -> CNAuthorizationStatus = { CNContactStore.authorizationStatus(for: .contacts) },
        requestContactsAccess: @escaping @Sendable () async -> Bool = { await ContactsFetcher.requestAccess() },
        fetchContacts: @escaping @Sendable () -> [ContactSummary] = { (try? ContactsFetcher.fetchAll()) ?? [] },
        announce: @escaping @MainActor (String) -> Void = OnboardingViewModel.postAnnouncement
    ) {
        self.contactsAuthorizationStatus = contactsAuthorizationStatus
        self.contactsStatus = contactsAuthorizationStatus()
        self.requestContactsAccess = requestContactsAccess
        self.fetchContacts = fetchContacts
        self.announce = announce
        self.coreDataStack = coreDataStack
        let context = coreDataStack.viewContext
        let personRepo = personRepository ?? CoreDataPersonRepository(context: context)
        let touchRepo = touchEventRepository ?? CoreDataTouchEventRepository(context: context)
        self.personRepository = personRepo
        self.cadenceRepository = cadenceRepository ?? CoreDataCadenceRepository(context: context)
        self.settingsRepository = settingsRepository ?? CoreDataAppSettingsRepository(context: context)
        self.contactImportService = ContactImportService(
            personRepository: personRepo,
            touchEventRepository: touchRepo,
            coreDataStack: coreDataStack
        )

        loadSettingsAndGroups()
    }

    convenience init(dependencies: AppDependencies) {
        self.init(
            personRepository: dependencies.personRepository,
            cadenceRepository: dependencies.cadenceRepository,
            touchEventRepository: dependencies.touchEventRepository,
            settingsRepository: dependencies.settingsRepository
        )
    }

    var filteredContacts: [ContactSummary] {
        guard !searchText.isEmpty else { return contacts }
        return contacts.filter { $0.displayName.localizedCaseInsensitiveContains(searchText) }
    }

    /// iOS 18+ limited Contacts access: only the people the user shared.
    var isLimitedAccess: Bool {
        ContactImportService.isLimitedAccess(contactsAuthorizationStatus())
    }

    /// Limited access with nobody shared yet: the picker offers the system
    /// contact access picker instead of an empty list.
    var showsLimitedEmptyState: Bool {
        isLimitedAccess && contacts.isEmpty
    }

    /// True when the system will not show the Contacts prompt again, so the
    /// only way to grant access is the Settings app.
    var contactsAccessNeedsSettings: Bool {
        contactsStatus == .denied || contactsStatus == .restricted
    }

    /// The success haptic on finishing: only when onboarding completes with
    /// notifications actually granted.
    var celebratesFinish: Bool {
        isCompleting && notificationsGranted
    }

    /// The selected people in the order the picker lists them: letter
    /// sections A-Z with "#" last, then by name within a section.
    var selectedContactsInPickerOrder: [ContactSummary] {
        contacts
            .filter { selectedContactIds.contains($0.identifier) }
            .sorted { lhs, rhs in
                let lhsLetter = NameOrder.sectionLetter(for: lhs.displayName)
                let rhsLetter = NameOrder.sectionLetter(for: rhs.displayName)
                if lhsLetter != rhsLetter { return NameOrder.sectionPrecedes(lhsLetter, rhsLetter) }
                return NameOrder.namePrecedes(lhs.displayName, rhs.displayName)
            }
    }

    /// The frequency everyone shares, or nil when people differ.
    var sharedCadenceId: UUID? {
        sharedValue(in: contactGroupSelections, fallback: selectedCadenceId ?? cadences.first?.id)
    }

    /// The last-connected answer everyone shares, or nil when people differ.
    var sharedLastTouch: LastTouchOption? {
        sharedValue(in: contactLastTouchSelections, fallback: .cantRemember)
    }

    /// "Set all" on the frequency step.
    func applyCadenceToAll(_ cadenceId: UUID) {
        for contactId in selectedContactIds {
            contactGroupSelections[contactId] = cadenceId
        }
    }

    /// "Set all" on the last-connected step.
    func applyLastTouchToAll(_ option: LastTouchOption) {
        for contactId in selectedContactIds {
            contactLastTouchSelections[contactId] = option
        }
    }

    /// Picker toolbar action: "Skip" with nobody picked, so the list never
    /// dead-ends; "Continue" once someone is selected.
    var contactPickerContinueTitle: String {
        selectedContactIds.isEmpty ? "Skip" : "Continue"
    }

    func start() {
        guard !hasImported else { return }
        rootStep = .welcome
        path = []
    }

    static func postAnnouncement(_ message: String) {
        UIAccessibility.post(notification: .announcement, argument: message)
    }

    /// Shown in the picker's cap notice and spoken on each blocked pick.
    static let capMessage = "The free version keeps up to \(ProConfig.freeContactLimit) people. Unlock Pro for more."

    func goBack() {
        guard canGoBack else { return }
        path.removeLast()
    }

    /// Writes from the `NavigationStack` (back button, swipe-back). Ignored
    /// while importing or completing, when going back is not allowed.
    func updatePath(_ newPath: [Step]) {
        guard !isImporting, !isCompleting else { return }
        path = newPath
    }

    func goToContactsPermission() {
        AnalyticsService.track("onboarding.started")
        pushAndNavigate(to: .contactsPermission)
    }

    func skipContactsPermission() {
        pushAndNavigate(to: .contactsRequired)
    }

    func requestContactsPermission() async {
        guard !isRequestingContacts else { return }
        isRequestingContacts = true
        defer { isRequestingContacts = false }
        let origin = step
        let granted = await requestContactsAccess()
        refreshContactsStatus()
        if granted {
            AnalyticsService.track("onboarding.contacts.granted")
            await showPicker(from: origin)
        } else {
            AnalyticsService.track("onboarding.contacts.denied")
            if step == origin { pushAndNavigate(to: .contactsRequired) }
        }
    }

    func requestContactsPermissionFromRequired() async {
        guard !isRequestingContacts else { return }
        isRequestingContacts = true
        defer { isRequestingContacts = false }
        let origin = step
        let granted = await requestContactsAccess()
        refreshContactsStatus()
        if granted {
            await showPicker(from: origin)
        }
    }

    /// Loads the shared contacts, then opens the picker, unless the user moved
    /// to another step while the request or the load was still running.
    private func showPicker(from origin: Step) async {
        await loadContacts()
        guard step == origin else { return }
        pushAndNavigate(to: .contactPicker)
    }

    /// Re-reads Contacts authorization when the app becomes active (the user
    /// may have changed it in Settings). If access was newly granted while the
    /// Contacts Required screen is showing, continues to the picker.
    func contactsAuthorizationMayHaveChanged() async {
        let hadAccess = Self.grantsAccess(contactsStatus)
        refreshContactsStatus()
        guard step == .contactsRequired, !isRequestingContacts else { return }
        guard !hadAccess, Self.grantsAccess(contactsStatus) else { return }
        isRequestingContacts = true
        defer { isRequestingContacts = false }
        await showPicker(from: .contactsRequired)
    }

    private static func grantsAccess(_ status: CNAuthorizationStatus) -> Bool {
        status == .authorized || ContactImportService.isLimitedAccess(status)
    }

    /// The quiet way past Contacts Required: no access, no sample people.
    func continueWithoutContacts() {
        useDemoData = false
        continueFromContactsRequired()
    }

    func continueFromContactsRequired() {
        if useDemoData {
            seedDemoData()
        } else {
            discardDemoData()
        }
        pushAndNavigate(to: stepBeforeFinishing)
    }

    func toggleSelection(for contactId: String) {
        var newSelection = selectedContactIds
        if newSelection.contains(contactId) {
            newSelection.remove(contactId)
        } else {
            newSelection.insert(contactId)
        }
        updateSelection(newSelection)
    }

    /// Selection writes from the picker's `List`, which may only report the
    /// rows it is showing: people hidden by an active search stay selected.
    func updateVisibleSelection(_ newSelection: Set<String>) {
        let visible = Set(filteredContacts.map(\.identifier))
        updateSelection(newSelection.union(selectedContactIds.subtracting(visible)))
    }

    /// Applies a selection from the picker. Removals always apply. A free user
    /// can add people up to the free limit; an addition that would pass it is
    /// blocked as a whole (never a partial add, per `ContactCapGate`) and
    /// shows the cap notice instead.
    func updateSelection(_ newSelection: Set<String>) {
        var result = selectedContactIds.intersection(newSelection)
        let added = newSelection.subtracting(selectedContactIds)
        let blocked = !added.isEmpty && ContactCapGate.wouldExceedFreeLimit(
            currentTrackedCount: result.count,
            adding: added.count,
            isPro: isPro
        )
        if !blocked {
            result.formUnion(added)
        }

        if blocked {
            AnalyticsService.track("pro.cap_blocked", parameters: ["source": "onboarding", "attempted": String(result.count + added.count)])
            showsCapNotice = true
            announce(Self.capMessage)
        } else if result.count < ProConfig.freeContactLimit {
            showsCapNotice = false
        }
        selectedContactIds = result
    }

    /// Called after the system contact access picker closes (limited access).
    /// Reloads the shared contacts and selects the newly shared people, within
    /// the free cap.
    func contactAccessPickerDidFinish(newlySharedIds: [String]) async {
        await loadContacts()
        let known = Set(contacts.map(\.identifier))
        updateSelection(selectedContactIds.union(newlySharedIds.filter(known.contains)))
    }

    func continueFromContactPicker() {
        // Pro may have lapsed since these people were picked: re-check the cap.
        if ContactCapGate.wouldExceedFreeLimit(currentTrackedCount: 0, adding: selectedContactIds.count, isPro: isPro) {
            AnalyticsService.track("pro.cap_blocked", parameters: ["source": "onboarding", "attempted": String(selectedContactIds.count)])
            showsCapNotice = true
            announce(Self.capMessage)
            return
        }
        AnalyticsService.track("onboarding.contacts.selected", parameters: ["count": String(selectedContactIds.count)])
        if selectedContactIds.isEmpty {
            pushAndNavigate(to: stepBeforeFinishing)
            return
        }

        seedGroupSelectionsIfNeeded()
        pushAndNavigate(to: .groupAssignment)
    }

    func continueFromGroupAssignment() {
        seedLastTouchSelectionsIfNeeded()
        pushAndNavigate(to: .lastTouchSeeding)
    }

    func continueFromLastTouchSeeding() {
        guard !isImporting else { return }
        isImporting = true
        Task {
            defer { isImporting = false }
            // Set before the await so a re-appearing flow cannot rewind mid-import.
            hasImported = true
            if await importSelectedContacts() {
                // Imported people are persisted, so the earlier steps must not be
                // re-run: the next step becomes the new root and the path empties.
                rootStep = stepBeforeFinishing
                path = []
            } else {
                // Nothing was saved: stay on this step with the back path intact so
                // the user can retry (the import service de-dups by cnIdentifier and
                // cleans up partial saves, so a retry is safe).
                hasImported = false
                ToastCenter.shared.showError(.saveFailed("Onboarding"))
            }
        }
    }

    /// The answer to "Share anonymous usage stats?" (#570). Nothing is sent
    /// about it, and analytics start only on a yes that was saved.
    func answerAnalytics(share: Bool) {
        var savedYes = false
        if var settings {
            let previous = settings
            settings.analyticsEnabled = share
            settings.analyticsAnswered = true
            let saved: Void? = handleWrite("OnboardingViewModel.answerAnalytics", fallback: .saveFailed("Onboarding")) {
                try settingsRepository.save(settings)
            }
            // A yes that wasn't saved must not be stored later by another save.
            self.settings = share && saved == nil ? previous : settings
            savedYes = share && saved != nil
        }
        // When the settings can't be read a no still counts, but a yes says
        // nothing: it isn't stored, and an earlier yes must not become a no.
        if settings != nil || !share { AnalyticsService.updateEnabled(savedYes) }
        pushAndNavigate(to: .notificationsPermission)
    }

    /// Notifications, by way of the analytics question until it is answered.
    private var stepBeforeFinishing: Step {
        settings?.analyticsAnswered == true ? .notificationsPermission : .analyticsConsent
    }

    func requestNotificationsPermission() async {
        guard !isImporting, !isCompleting else { return }
        isImporting = true
        defer { isImporting = false }
        let center = UNUserNotificationCenter.current()
        let granted = await withCheckedContinuation { continuation in
            center.requestAuthorization(options: [.alert, .sound, .badge]) { allowed, _ in
                continuation.resume(returning: allowed)
            }
        }

        notificationsGranted = granted
        updateNotificationsEnabled(granted)

        // Denied or allowed, onboarding is done; Settings can turn reminders on later.
        completeOnboarding()
    }

    func skipNotifications() {
        completeOnboarding()
    }

    private func refreshContactsStatus() {
        contactsStatus = contactsAuthorizationStatus()
    }

    private func pushAndNavigate(to newStep: Step) {
        guard path.last != newStep else { return }
        // Picking real people ends the sample-data path, however it was reached.
        if newStep == .contactPicker { discardDemoData() }
        path.append(newStep)
    }

    /// Uses the same fallback as the rows, so "Set all" never reads "Mixed"
    /// while every row shows the same value.
    private func sharedValue<Value: Equatable>(in selections: [String: Value], fallback: Value?) -> Value? {
        let values = selectedContactIds.map { selections[$0] ?? fallback }
        guard let first = values.first, let value = first,
              values.allSatisfy({ $0 == value }) else { return nil }
        return value
    }

    private func loadSettingsAndGroups() {
        settings = settingsRepository.fetch()
        cadences = cadenceRepository.fetchAll()
        selectedCadenceId = cadences.first(where: { $0.name == "Monthly" })?.id ?? cadences.first?.id
        isOnboardingCompleted = settings?.onboardingCompleted ?? false
        // Quit after the import but before finishing: the picked people are
        // saved, so carry on where they left off (#587). Sample people don't count.
        if !isOnboardingCompleted, personRepository.trackedCount() > 0 {
            hasImported = true
            rootStep = stepBeforeFinishing
        }
        isLoading = false
    }

    private func loadContacts() async {
        let fetchContacts = fetchContacts
        let result = await Task.detached(priority: .userInitiated) { () -> [ContactSummary] in
            fetchContacts().filter(\.hasName)
        }.value

        contacts = result
    }

    private func importSelectedContacts() async -> Bool {
        guard !selectedContactIds.isEmpty else { return true }
        let selected = contacts.filter { selectedContactIds.contains($0.identifier) }
        return await contactImportService.importSelectedContacts(
            selected,
            groupAssignments: contactGroupSelections,
            lastTouchSelections: contactLastTouchSelections
        )
    }

    private func seedLastTouchSelectionsIfNeeded() {
        for contactId in selectedContactIds {
            if contactLastTouchSelections[contactId] == nil {
                contactLastTouchSelections[contactId] = .cantRemember
            }
        }
    }

    private func seedGroupSelectionsIfNeeded() {
        guard let defaultCadenceId = selectedCadenceId else { return }
        for contactId in selectedContactIds {
            if contactGroupSelections[contactId] == nil {
                contactGroupSelections[contactId] = defaultCadenceId
            }
        }
    }

    private func updateNotificationsEnabled(_ enabled: Bool) {
        guard var settings else { return }
        settings.notificationsEnabled = enabled
        handleWrite("OnboardingViewModel.updateNotificationsEnabled", fallback: .saveFailed("Onboarding")) {
            try settingsRepository.save(settings)
        }
        self.settings = settings
    }

    private func seedDemoData() {
        guard var settings else { return }
        settings.demoModeEnabled = true
        handleWrite("OnboardingViewModel.seedDemoData", fallback: .saveFailed("Onboarding")) {
            try settingsRepository.save(settings)
        }
        self.settings = settings

        let context = demoContext
        context.perform {
            // Create seeder inside closure to avoid capturing non-Sendable type
            DemoDataSeeder(context: context).seedIfNeeded()
        }
    }

    /// Swipe-back can leave "Try with sample data" behind: remove the sample
    /// people and turn demo mode off again.
    private func discardDemoData() {
        guard var settings, settings.demoModeEnabled else { return }
        settings.demoModeEnabled = false
        handleWrite("OnboardingViewModel.discardDemoData", fallback: .saveFailed("Onboarding")) {
            try settingsRepository.save(settings)
        }
        self.settings = settings

        let context = demoContext
        context.perform {
            DemoDataSeeder(context: context).removeAll()
        }
    }

    private func completeOnboarding() {
        guard !isCompleting else { return }
        AnalyticsService.track("onboarding.completed")
        guard var settings else { return }
        settings.onboardingCompleted = true
        // #402: stamp the tour as seen in the same save so ContentView never
        // mounts WalkthroughHost on the first post-onboarding render.
        settings.tutorialCompleted = true
        settings.tutorialVersion = WalkthroughCoordinator.currentVersion
        handleWrite("OnboardingViewModel.completeOnboarding", fallback: .saveFailed("Onboarding")) {
            try settingsRepository.save(settings)
        }
        self.settings = settings
        // ContentView reloads now, so the main tabs are first built with the
        // tour already marked as seen.
        NotificationCenter.default.post(name: .settingsDidChange, object: nil)

        // Fill the progress view, then hand off to Home (ContentView
        // cross-fades). SwiftUI fires the completion exactly once, right
        // away when nothing animates, so I22's flag is always set (#448).
        // With Reduce Motion on it's the `Motion.fade` cross-fade instead.
        let animation = MotionPolicy.animation(
            Motion.standard,
            reduceMotion: UIAccessibility.isReduceMotionEnabled,
            fadeWhenReduced: true
        )
        withAnimation(animation, completionCriteria: .logicallyComplete) {
            isCompleting = true
        } completion: { [weak self] in
            self?.isOnboardingCompleted = true
        }
    }
}
