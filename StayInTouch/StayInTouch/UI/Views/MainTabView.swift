//
//  MainTabView.swift
//  KeepInTouch
//

import SwiftUI

struct MainTabView: View {
    @StateObject private var viewModel = HomeViewModel()
    @ObservedObject private var deepLinkRouter = DeepLinkRouter.shared
    @StateObject private var selectionCoordinator = SelectionCoordinator()
    @State private var selectedPerson: Person?
    @State private var freshStartReason: FreshStartDetector.Reason?
    @State private var bulkLogState: BulkLogPresentation?
    @State private var recentGroups: [RecentGroup] = []
    @State private var paywallTrigger: PaywallTrigger?
    private let recentGroupsStore = RecentGroupsStore()
    @Environment(\.dependencies) private var dependencies
    @EnvironmentObject private var purchaseManager: PurchaseManager

    var body: some View {
        TabView(selection: $deepLinkRouter.selectedTab) {
            // Values 0-2 are the deep-link router's tab indices (I49).
            Tab("Home", systemImage: "house", value: 0) {
                HomeView(
                    viewModel: viewModel,
                    selectionCoordinator: selectionCoordinator,
                    recentGroups: recentGroups,
                    selectPerson: { selectedPerson = $0 }
                )
                // On the tab's content, so the toast sits above the tab bar.
                .toastHost()
                .selectionCommitBar(selectionCoordinator, onCommit: commitBulkLog)
            }

            Tab("Contacts", systemImage: "person.2", value: 1) {
                ContactsListView(
                    viewModel: viewModel,
                    selectionCoordinator: selectionCoordinator,
                    recentGroups: recentGroups,
                    selectPerson: { selectedPerson = $0 }
                )
                .toastHost()
                .selectionCommitBar(selectionCoordinator, onCommit: commitBulkLog)
            }

            Tab("Settings", systemImage: "gearshape", value: 2) {
                NavigationStack {
                    SettingsView()
                }
                .toastHost()
            }
        }
        .toolbarBackground(.visible, for: .tabBar)
        // The one tint (#446): ink, which `AccentColor` mirrors, so sheets
        // and alerts that don't inherit this environment match it too.
        .tint(DS.Colors.ink)
        // One selection haptic for select taps on both tabs (P39, B13): here,
        // not on each tab, since both tabs stay alive and watch one selection.
        .sensoryFeedback(.selection, trigger: selectionCoordinator.selection) { _, _ in
            SelectionCoordinator.firesSelectionHaptic(isSelectMode: selectionCoordinator.isSelectMode)
        }
        .sheet(item: $selectedPerson) { person in
            NavigationStack {
                PersonDetailView(person: person)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            closeDetailButton
                        }
                    }
            }
            .environmentObject(purchaseManager)
            .presentationDetents([.large])
        }
        .sheet(item: $bulkLogState) { state in
            bulkLogSheet(for: state)
        }
        .sheet(item: $paywallTrigger) { trigger in
            PaywallView(source: trigger.source)
                .environmentObject(purchaseManager)
        }
        .onChange(of: deepLinkRouter.pending) { _, newValue in
            if newValue != nil { processPendingDeepLink() }
        }
        .onAppear {
            processPendingDeepLink()
            recentGroups = recentGroupsStore.load()
            // onChange misses the initial value when evaluation
            // completes during HomeViewModel.init() before the
            // modifier is registered, so check it here.
            if let reason = viewModel.freshStartReason, selectedPerson == nil {
                freshStartReason = reason
            }
        }
        .onChange(of: viewModel.freshStartReason) { _, newValue in
            if newValue != nil && selectedPerson == nil {
                freshStartReason = newValue
            }
        }
        .fullScreenCover(item: $freshStartReason, onDismiss: {
            // SwiftUI defers re-rendering of views behind a
            // fullScreenCover, so the Home tab may still show
            // stale status indicators after executeFreshStart()
            // updates data while the cover is up. Re-loading
            // here fires after the cover is fully gone,
            // guaranteeing the visible view re-renders.
            viewModel.load()
        }) { reason in
            FreshStartPromptView(
                reason: reason,
                onFreshStart: {
                    // A failed reset keeps the prompt up; its toast shows over it.
                    if await viewModel.executeFreshStart() {
                        freshStartReason = nil
                    }
                },
                onDismiss: {
                    viewModel.dismissFreshStartPrompt()
                    freshStartReason = nil
                }
            )
            // The tab's toast host sits behind this cover. At the top here,
            // clear of Start fresh and Not now.
            .toastHost(.top(DS.Spacing.sm))
        }
    }

    /// The system close button (glass X).
    private var closeDetailButton: some View {
        Button(role: .close) { selectedPerson = nil }
            .accessibilityLabel("Close contact details")
    }

    // MARK: - Deep Link Processing

    private func processPendingDeepLink() {
        guard let destination = deepLinkRouter.pending else { return }
        deepLinkRouter.pending = nil

        switch destination {
        case .person(let id):
            deepLinkRouter.selectedTab = 0
            if let person = dependencies.personRepository.fetch(id: id) {
                selectedPerson = person
            }
        case .home:
            deepLinkRouter.selectedTab = 0
            viewModel.selectedCadenceId = nil
            viewModel.selectedGroupId = nil
            viewModel.applyFilters()
        case .paywall:
            deepLinkRouter.selectedTab = 0
            // Guard against an already-Pro user tapping a stale locked widget
            // (purchased, but its timeline hadn't reloaded yet) — never flash
            // the paywall at someone who's already entitled.
            guard !purchaseManager.isPro else { return }
            AnalyticsService.track("pro.gate_tapped", parameters: ["source": "widget"])
            paywallTrigger = PaywallTrigger(source: "widget")
        }
    }

    // MARK: - Bulk Log

    /// Snapshot of the bulk-log sheet's pre-fill state. Created on every
    /// commit (first pass or batch edit). While editing a batch,
    /// the values carry forward from the prior pass.
    struct BulkLogPresentation: Identifiable {
        let id = UUID()
        let people: [Person]
        var method: TouchMethod = .irl
        var notes: String = ""
        var date: Date = Date()
        var timeOfDay: TimeOfDay? = nil
    }

    private func commitBulkLog() {
        guard selectionCoordinator.hasSelection else { return }
        if !purchaseManager.isPro {
            AnalyticsService.track("pro.gate_tapped", parameters: ["source": "bulk_log"])
            paywallTrigger = PaywallTrigger(source: "bulk_log")
            return
        }
        let ids = Array(selectionCoordinator.selection)
        let people = ids.compactMap { dependencies.personRepository.fetch(id: $0) }
        if let ctx = selectionCoordinator.batchEdit {
            // Editing an existing batch — pre-fill form values from the
            // prior pass so users don't retype.
            bulkLogState = BulkLogPresentation(
                people: people,
                method: ctx.method,
                notes: ctx.notes,
                date: ctx.date,
                timeOfDay: ctx.timeOfDay
            )
        } else {
            bulkLogState = BulkLogPresentation(people: people)
        }
    }

    @ViewBuilder
    private func bulkLogSheet(for state: BulkLogPresentation) -> some View {
        BulkLogTouchModal(
            people: state.people,
            initialMethod: state.method,
            initialNotes: state.notes,
            initialDate: state.date,
            initialTimeOfDay: state.timeOfDay,
            isBatchEdit: selectionCoordinator.isEditingBatch,
            onSave: { method, notes, date, timeOfDay, peopleIds in
                handleBulkSave(
                    method: method,
                    notes: notes,
                    date: date,
                    timeOfDay: timeOfDay,
                    finalPersonIds: peopleIds
                )
            },
            onRemove: { id in
                selectionCoordinator.remove(id)
            }
        )
    }

    /// Routes the modal's Done event to either a fresh `execute` (first
    /// pass) or a `reconcile` (batch edit). Both paths post a success
    /// toast that offers another "Forgot someone?" round — every commit
    /// rolls into the next `BatchEditContext`.
    private func handleBulkSave(
        method: TouchMethod,
        notes: String?,
        date: Date,
        timeOfDay: TimeOfDay?,
        finalPersonIds: [UUID]
    ) -> Bool {
        let useCase = BulkLogTouchUseCase(
            personRepository: dependencies.personRepository,
            touchEventRepository: dependencies.touchEventRepository
        )
        let editing = selectionCoordinator.batchEdit

        do {
            let nextContext: BatchEditContext?
            let toastMessage: String
            let skippedCount: Int

            if let editing {
                // BATCH EDIT pass: take the prior log back, then log the
                // final selection.
                let result = try useCase.reconcile(
                    priorEventIds: editing.priorEventIds,
                    priorPersonIds: editing.priorPersonIds,
                    priorClocks: editing.priorClocks,
                    finalPersonIds: finalPersonIds,
                    method: method,
                    notes: notes,
                    date: date,
                    timeOfDay: timeOfDay
                )
                AnalyticsService.track("bulk_log.reconciled", parameters: [
                    "added": String(result.added),
                    "removed": String(result.removed),
                    "method": method.rawValue
                ])
                nextContext = BatchEditContext.make(
                    from: result.writtenEvents,
                    method: method,
                    notes: notes,
                    date: date,
                    timeOfDay: timeOfDay,
                    clocksBefore: result.clocksBefore
                )
                let n = result.writtenEvents.count
                toastMessage = "Updated \(n) \(n == 1 ? "connection" : "connections")"
                skippedCount = result.skippedPersonIds.count
            } else {
                // FIRST PASS: write fresh events for the selection. The
                // returned `writtenEvents` seed the next BatchEditContext.
                let result = try useCase.execute(
                    personIds: finalPersonIds,
                    method: method,
                    notes: notes,
                    date: date,
                    timeOfDay: timeOfDay
                )
                AnalyticsService.track("bulk_log.committed", parameters: [
                    "count": String(result.touchEventsWritten),
                    "method": method.rawValue
                ])
                nextContext = BatchEditContext.make(
                    from: result.writtenEvents,
                    method: method,
                    notes: notes,
                    date: date,
                    timeOfDay: timeOfDay,
                    clocksBefore: result.clocksBefore
                )
                let n = result.touchEventsWritten
                toastMessage = "Logged \(n) \(n == 1 ? "connection" : "connections")"
                skippedCount = result.skippedPersonIds.count
            }

            // RecentGroups always reflects the *final* set of people in
            // the batch (post-edit), not the cumulative union — that way
            // if a user starts with [A,B,C,D] then edits to [A,B] the
            // recent-groups entry is the edited pair, matching their
            // actual mental model of "the dinner I had".
            if let nextContext, !nextContext.priorPersonIds.isEmpty {
                recentGroupsStore.append(personIds: nextContext.priorPersonIds)
                recentGroups = recentGroupsStore.load()
            }

            // HomeView observes `.personDidChange` and reloads.
            NotificationCenter.default.post(name: .personDidChange, object: nil)

            var message = toastMessage
            if skippedCount > 0 {
                message += " (skipped \(skippedCount))"
            }

            // Offer another round of editing only when there's something
            // to edit (at least one event survived the reconcile).
            let canOfferAnotherRound = (nextContext?.priorEvents.isEmpty == false)
            ToastCenter.shared.show(
                message,
                actionTitle: canOfferAnotherRound ? "Forgot someone?" : nil
            ) {
                AnalyticsService.track("forgot_someone.tapped")
                guard let nextContext else { return }
                // Re-enter select mode with the FINAL group pre-selected
                // — the user can now add or remove freely, and the next
                // commit will reconcile against this batch.
                bulkLogState = nil
                selectionCoordinator.enterBatchEdit(nextContext)
            }

            // Fire only after the write succeeded (the catch below skips this).
            Haptics.success()
            bulkLogState = nil
            // exit() also drops the batch-edit context (I7).
            selectionCoordinator.exit()
            return true
        } catch {
            AppLogger.logError(error, category: AppLogger.viewModel, context: "MainTabView.handleBulkSave")
            // The sheet stays open with its own alert (a toast would sit
            // behind it), so typed notes and selection survive a retry.
            return false
        }
    }
}
