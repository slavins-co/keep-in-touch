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
import UIKit
import UserNotifications

@MainActor
final class OnboardingViewModel: ObservableObject, ViewModelErrorHandling {
    enum Step {
        case welcome
        case contactsPermission
        case contactsRequired
        case contactPicker
        case groupAssignment
        case lastTouchSeeding
        case notificationsPermission
        case notificationsSkipped
    }

    @Published var isLoading = true
    @Published var isOnboardingCompleted = false
    @Published var isCompleting = false
    @Published var isImporting = false
    @Published var step: Step = .welcome
    private(set) var stepHistory: [Step] = []

    var canGoBack: Bool { !stepHistory.isEmpty }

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
        case .notificationsPermission: return 0.85
        case .notificationsSkipped:    return 0.95
        }
    }

    @Published var contacts: [ContactSummary] = []
    @Published var selectedContactIds: Set<String> = []
    @Published var searchText = ""
    @Published var useDemoData = false

    @Published var cadences: [Cadence] = []
    @Published var selectedCadenceId: UUID?
    @Published var contactGroupSelections: [String: UUID] = [:]
    @Published var contactLastTouchSelections: [String: LastTouchOption] = [:]

    private let coreDataStack: CoreDataStack
    private let personRepository: PersonRepository
    private let cadenceRepository: CadenceRepository
    private let settingsRepository: AppSettingsRepository
    private let contactImportService: ContactImportService

    private let contactsAuthorizationStatus: () -> CNAuthorizationStatus
    private let openSettings: @MainActor () -> Void

    private var settings: AppSettings?

    init(
        coreDataStack: CoreDataStack = .shared,
        personRepository: PersonRepository? = nil,
        cadenceRepository: CadenceRepository? = nil,
        touchEventRepository: TouchEventRepository? = nil,
        settingsRepository: AppSettingsRepository? = nil,
        contactsAuthorizationStatus: @escaping () -> CNAuthorizationStatus = { CNContactStore.authorizationStatus(for: .contacts) },
        openSettings: @escaping @MainActor () -> Void = OnboardingViewModel.openSystemSettings
    ) {
        self.contactsAuthorizationStatus = contactsAuthorizationStatus
        self.openSettings = openSettings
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

    func start() {
        stepHistory = []
        step = .welcome
    }

    static func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    /// True when the system will not show the Contacts prompt again, so the
    /// only way to grant access is the Settings app.
    var contactsAccessNeedsSettings: Bool {
        let status = contactsAuthorizationStatus()
        return status == .denied || status == .restricted
    }

    func goBack() {
        guard !isImporting else { return }
        guard let previousStep = stepHistory.popLast() else { return }
        step = previousStep
    }

    func goToContactsPermission() {
        AnalyticsService.track("onboarding.started")
        pushAndNavigate(to: .contactsPermission)
    }

    func skipContactsPermission() {
        pushAndNavigate(to: .contactsRequired)
    }

    func requestContactsPermission() async {
        let granted = await ContactsFetcher.requestAccess()
        if granted {
            AnalyticsService.track("onboarding.contacts.granted")
            await loadContacts()
            pushAndNavigate(to: .contactPicker)
        } else {
            AnalyticsService.track("onboarding.contacts.denied")
            pushAndNavigate(to: .contactsRequired)
        }
    }

    /// Primary action on the Contacts-required screen: after a denial the
    /// system prompt cannot reappear, so send the user to Settings instead.
    func enableContactsFromRequired() async {
        if contactsAccessNeedsSettings {
            openSettings()
        } else {
            await requestContactsPermissionFromRequired()
        }
    }

    func requestContactsPermissionFromRequired() async {
        let granted = await ContactsFetcher.requestAccess()
        if granted {
            await loadContacts()
            pushAndNavigate(to: .contactPicker)
        } else {
            // The status just changed to denied; re-render so the button
            // switches to "Open Settings".
            refreshContactsAccessStatus()
        }
    }

    /// `contactsAccessNeedsSettings` reads live system state that SwiftUI
    /// cannot observe; call this when that state may have changed (after a
    /// prompt, or on returning to the foreground from Settings).
    func refreshContactsAccessStatus() {
        objectWillChange.send()
    }

    func continueFromContactsRequired() {
        if useDemoData {
            seedDemoData()
        }
        pushAndNavigate(to: .notificationsPermission)
    }

    func toggleSelection(for contactId: String) {
        if selectedContactIds.contains(contactId) {
            selectedContactIds.remove(contactId)
        } else {
            selectedContactIds.insert(contactId)
        }
    }

    func continueFromContactPicker() {
        AnalyticsService.track("onboarding.contacts.selected", parameters: ["count": String(selectedContactIds.count)])
        if selectedContactIds.isEmpty {
            pushAndNavigate(to: .notificationsPermission)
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
            if await importSelectedContacts() {
                // Imported people are persisted; earlier steps must not be re-run.
                stepHistory = []
                step = .notificationsPermission
            } else {
                // Nothing was saved: stay on this step with the back path intact so
                // the user can retry (the import service de-dups by cnIdentifier and
                // cleans up partial saves, so a retry is safe).
                ErrorToastManager.shared.show(.saveFailed("Onboarding"))
            }
        }
    }

    func requestNotificationsPermission() async {
        guard !isImporting else { return }
        isImporting = true
        defer { isImporting = false }
        let center = UNUserNotificationCenter.current()
        let granted = await withCheckedContinuation { continuation in
            center.requestAuthorization(options: [.alert, .sound, .badge]) { allowed, _ in
                continuation.resume(returning: allowed)
            }
        }

        updateNotificationsEnabled(granted)

        if granted {
            completeOnboarding()
        } else {
            pushAndNavigate(to: .notificationsSkipped)
        }
    }

    func skipNotifications() {
        pushAndNavigate(to: .notificationsSkipped)
    }

    func finishFromNotificationsSkipped() {
        completeOnboarding()
    }

    private func pushAndNavigate(to newStep: Step) {
        stepHistory.append(step)
        step = newStep
    }

    private func loadSettingsAndGroups() {
        settings = settingsRepository.fetch()
        cadences = cadenceRepository.fetchAll()
        selectedCadenceId = cadences.first(where: { $0.name == "Monthly" })?.id ?? cadences.first?.id
        isOnboardingCompleted = settings?.onboardingCompleted ?? false
        isLoading = false
    }

    private func loadContacts() async {
        let result = await Task.detached(priority: .userInitiated) { () -> [ContactSummary] in
            return (try? ContactsFetcher.fetchAll()) ?? []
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

        let backgroundContext = coreDataStack.newBackgroundContext()
        backgroundContext.perform {
            // Create seeder inside closure to avoid capturing non-Sendable type
            DemoDataSeeder(context: backgroundContext).seedIfNeeded()
        }
    }

    private func completeOnboarding() {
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

        // Phase 1: Fill progress bar to 100%
        isCompleting = true

        // Phase 2: Transition to home after animation completes
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            isOnboardingCompleted = true
        }
    }
}
