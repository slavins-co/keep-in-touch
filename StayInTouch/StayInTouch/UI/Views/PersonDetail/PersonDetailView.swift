//
//  PersonDetailView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

struct PersonDetailView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dependencies) private var dependencies
    @EnvironmentObject private var purchaseManager: PurchaseManager

    @StateObject private var viewModel: PersonDetailViewModel

    // Modal state (replaces 12 individual booleans/optionals)
    @State private var activeSheet: PersonDetailSheet?
    @State private var activeAlert: PersonDetailAlert?

    // Contact Settings sheet (#406). Sheets and alerts its rows open are
    // presented from inside that sheet, so they use their own state.
    @State private var showContactSettings = false
    @State private var settingsSheet: PersonDetailSheet?
    @State private var settingsAlert: PersonDetailAlert?

    // Set by the remove confirmation; acted on once its alert is gone.
    @State private var removalRequested = false

    // Inline toggles
    @State private var showFullHistory = false
    @State private var settingsExpanded: Bool

    // Date picker working values
    @State private var pickedResumeDate = Date()
    @State private var workingReminderTime = Date()
    @State private var pickedSnoozeDate = Date()
    @State private var pickedCustomDueDate = Date()

    // Quick action undo state
    @State private var pendingQuickActionMethod: TouchMethod?
    @State private var pendingQuickActionTouch: TouchEvent?
    @State private var showQuickActionUndo = false
    @State private var quickActionUndoTimer: Task<Void, Never>?

    init(person: Person, mode: PersonDetailViewModel.Mode = .normal) {
        _viewModel = StateObject(wrappedValue: PersonDetailViewModel(
            person: person,
            mode: mode,
            removalStore: AppDependencies.shared.personRemovalStore
        ))
        // No declaration default: with @State as a macro (27 SDK) an init assignment
        // is discarded when an inline default exists (TN3211).
        self.settingsExpanded = Self.initialSettingsExpanded(for: mode)
    }

    /// Preview/tutorial mode opens the settings zone; normal mode starts collapsed.
    static func initialSettingsExpanded(for mode: PersonDetailViewModel.Mode) -> Bool {
        if case .preview = mode { return true }
        return false
    }

    /// The walkthrough (preview mode) anchors on the inline settings rows, so
    /// it keeps them. Normal mode reaches Contact Settings from the toolbar.
    static func showsInlineSettings(for mode: PersonDetailViewModel.Mode) -> Bool {
        if case .preview = mode { return true }
        return false
    }

    static func removedToastMessage(for person: Person) -> String {
        "Removed \(person.displayName)"
    }

    /// A confirmed removal waits until no alert is up: dismissing the sheet,
    /// or presenting the failure alert, under a closing alert can be dropped.
    static func isRemovalReady(requested: Bool, alert: PersonDetailAlert?, settingsAlert: PersonDetailAlert?) -> Bool {
        requested && alert == nil && settingsAlert == nil
    }

    var body: some View {
        ScrollViewReader { scrollProxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // TIER 1: Hero Zone
                    PersonHeroSection(
                        viewModel: viewModel,
                        onBirthdayEdit: { activeSheet = .birthdayEditor },
                        onResumePrompt: { activeAlert = .resumePrompt },
                        onRemoveConfirm: { activeAlert = .removeConfirm },
                        onLinkContact: {
                            ContactPickerPresenter.present { cnIdentifier in
                                viewModel.relinkContact(cnIdentifier: cnIdentifier)
                            }
                        }
                    )
                    .tutorialAnchor(TutorialAnchor.personHero)
                    .tutorialScrollID(TutorialAnchor.personHero, isPreview: viewModel.isPreview)

                    PersonQuickActionsBar(
                        viewModel: viewModel,
                        onQuickAction: { open($0) },
                        onMessageWith: { openMessage(with: $0) },
                        onFaceTime: { faceTime() }
                    )
                    .opacity(viewModel.person.contactUnavailable ? 0.4 : 1.0)
                    .disabled(viewModel.person.contactUnavailable)
                    .tutorialAnchor(TutorialAnchor.personQuickActions)
                    .tutorialScrollID(TutorialAnchor.personQuickActions, isPreview: viewModel.isPreview)

                    SubtleDivider()

                    // TIER 2: Context Zone
                    PersonConversationContextCard(viewModel: viewModel)
                        .tutorialAnchor(TutorialAnchor.personNextTouchNotes)
                        .tutorialScrollID(TutorialAnchor.personNextTouchNotes, isPreview: viewModel.isPreview)

                    SubtleDivider()

                    PersonTouchHistorySection(
                        viewModel: viewModel,
                        showFullHistory: $showFullHistory,
                        onEditTouch: { activeSheet = .editTouch($0) },
                        onDeleteTouch: { activeAlert = .deleteConfirm($0) }
                    )
                    .tutorialAnchor(TutorialAnchor.personTimeline)
                    .tutorialScrollID(TutorialAnchor.personTimeline, isPreview: viewModel.isPreview)

                    // TIER 3: Settings Zone. Walkthrough only; normal mode
                    // opens it from the toolbar's Edit button.
                    if Self.showsInlineSettings(for: viewModel.mode) {
                        SubtleDivider()

                        PersonSettingsSection(
                            viewModel: viewModel,
                            settingsExpanded: $settingsExpanded,
                            onAction: { handleSettingsAction($0) }
                        )
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(DS.Colors.paper)
            .onReceive(NotificationCenter.default.publisher(for: .tutorialScrollToAnchor)) { note in
                guard viewModel.isPreview, let anchor = note.object as? String else { return }
                MotionPolicy.withMotion(Motion.sheet, reduceMotion: reduceMotion) {
                    scrollProxy.scrollTo(anchor, anchor: .center)
                }
            }
        }
        .personDetailBottomBar { logConnectionButton }
        .navigationTitle(viewModel.person.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { detailToolbar }
        .sheet(item: $activeSheet) { sheet in
            sheetContent(for: sheet)
        }
        .sheet(isPresented: $showContactSettings, onDismiss: { settingsSheet = nil; settingsAlert = nil }) {
            contactSettingsSheet
        }
        .detailAlert($activeAlert, actions: alertActions(for:), message: alertMessage(for:))
        .onChange(of: Self.isRemovalReady(requested: removalRequested, alert: activeAlert, settingsAlert: settingsAlert)) { _, ready in
            guard ready else { return }
            removalRequested = false
            removeAndClose()
        }
        .confirmationDialog("Choose a number", isPresented: $viewModel.showPhonePicker) {
            ForEach(viewModel.phoneNumbers) { phone in
                Button("\(phone.label): \(phone.value)") {
                    guard let routing = viewModel.pendingPhoneRouting,
                          let url = viewModel.routeActionWithValue(routing, value: phone.value) else {
                        viewModel.cancelPendingPhonePicker()
                        return
                    }
                    executeQuickAction(url: url, routing: routing)
                    viewModel.cancelPendingPhonePicker()
                }
            }
            Button("Cancel", role: .cancel) {
                viewModel.cancelPendingPhonePicker()
            }
        }
        .confirmationDialog("Choose an email", isPresented: $viewModel.showEmailPicker) {
            ForEach(viewModel.emailAddresses) { email in
                Button("\(email.label): \(email.value)") {
                    guard let url = viewModel.openEmailActionWithValue(email.value) else { return }
                    executeQuickAction(url: url, method: .email, onFailure: nil)
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .overlay(alignment: .top) {
            if showQuickActionUndo, let method = pendingQuickActionMethod {
                quickActionUndoBanner(method: method)
                    .transition(MotionPolicy.transition(edge: .top, reduceMotion: reduceMotion))
            }
        }
        .motion(Motion.standard, value: showQuickActionUndo, fadeWhenReduced: true)
        .onAppear {
            viewModel.load()
        }
        .task {
            await viewModel.refreshContactInfo()
        }
        .onDisappear {
            // Never delete here (#406): a removal has already happened, with
            // its undo on the Home toast, before the sheet closes.
            NotificationCenter.default.post(name: .personDidChange, object: viewModel.person.id)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active, pendingQuickActionMethod != nil {
                showQuickActionUndo = true
                // One timer at a time, so an earlier action's can't close this banner.
                quickActionUndoTimer?.cancel()
                quickActionUndoTimer = Task {
                    try? await Task.sleep(for: .seconds(DS.Timing.undoBannerSeconds))
                    guard !Task.isCancelled else { return }
                    dismissQuickActionUndo()
                }
            }
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var detailToolbar: some ToolbarContent {
        if !viewModel.isPreview {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Edit") { showContactSettings = true }
                    .accessibilityLabel("Edit contact settings")

                Menu {
                    Button("Remove from Keep In Touch", systemImage: "trash", role: .destructive) {
                        activeAlert = .removeConfirm
                    }
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
                .accessibilityLabel("More actions")
            }
        }
    }

    // MARK: - Log Connection

    private var logConnectionButton: some View {
        Button {
            activeSheet = .logTouch
        } label: {
            Text("Log Connection")
                .font(DS.Typography.ctaButton)
                .foregroundStyle(DS.Colors.onInk)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .accessibilityLabel("Log connection with \(viewModel.person.displayName)")
        .tutorialAnchor(TutorialAnchor.personLogTouch)
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.md)
    }

    // MARK: - Contact Settings Sheet

    private var contactSettingsSheet: some View {
        NavigationStack {
            ScrollView {
                PersonSettingsSection(
                    viewModel: viewModel,
                    settingsExpanded: .constant(true),
                    onAction: { handleSettingsAction($0) },
                    collapsible: false
                )
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.md)
            }
            .background(DS.Colors.pageBg)
            .navigationTitle("Contact Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showContactSettings = false }
                        .accessibilityLabel("Close contact settings")
                }
            }
            .sheet(item: $settingsSheet) { sheet in
                sheetContent(for: sheet)
            }
            .detailAlert($settingsAlert, actions: alertActions(for:), message: alertMessage(for:))
        }
        .environmentObject(purchaseManager)
    }

    // MARK: - Sheet Content

    @ViewBuilder
    private func sheetContent(for sheet: PersonDetailSheet) -> some View {
        switch sheet {
        case .logTouch:
            LogTouchModal { method, notes, date, timeOfDay in
                // Close only after a successful save; otherwise the sheet stays
                // open with the typed notes and says so (#369).
                guard viewModel.logTouch(method: method, notes: notes, date: date, timeOfDay: timeOfDay) else {
                    return false
                }
                Haptics.success()
                closeSheet()
                return true
            }
        case .editTouch(let touch):
            EditTouchModal(touch: touch, onSave: { method, notes, timeOfDay in
                viewModel.updateTouch(touch, method: method, notes: notes, timeOfDay: timeOfDay); closeSheet()
            }, onDelete: { viewModel.deleteTouch(touch); closeSheet() })
        case .changeCadence:
            CadencePickerSheet(cadences: viewModel.cadences, selectedId: viewModel.person.cadenceId,
                             onSelect: { viewModel.changeCadence(to: $0) }).presentationDetents([.medium])
        case .manageGroups:
            GroupManagerSheet(groups: viewModel.groups, selectedIds: Set(viewModel.person.groupIds),
                            onAdd: { viewModel.addGroup($0) }, onRemove: { viewModel.removeGroup($0) }).presentationDetents([.medium])
        case .resumeDatePicker:
            datePickerSheet("Last Connection", selection: $pickedResumeDate) { viewModel.resumeAndUpdateLastTouch(date: pickedResumeDate) }
        case .reminderTimePicker:
            datePickerSheet("Reminder Time", selection: $workingReminderTime, components: .hourAndMinute, useWheel: true) {
                viewModel.setCustomBreachTime(LocalTime.from(date: workingReminderTime))
            }.onAppear { workingReminderTime = reminderTimeDate() }
        case .snoozeDatePicker:
            datePickerSheet("Snooze Until", selection: $pickedSnoozeDate, minDate: Date()) { viewModel.snooze(until: pickedSnoozeDate) }
        case .customDueDatePicker:
            datePickerSheet("Due Date", selection: $pickedCustomDueDate, minDate: Date()) { viewModel.setCustomDueDate(pickedCustomDueDate) }
        case .birthdayEditor:
            BirthdayEditorSheet(birthday: viewModel.displayBirthday,
                                onSave: { viewModel.setBirthday($0); closeSheet() },
                                onClear: { viewModel.setBirthday(nil); closeSheet() })
        case .paywall(let source):
            PaywallView(source: source).environmentObject(purchaseManager)
        }
    }

    // MARK: - Alert Content

    @ViewBuilder
    private func alertActions(for alert: PersonDetailAlert) -> some View {
        switch alert {
        case .resumePrompt:
            Button("Today") { viewModel.resumeAndUpdateLastTouch(date: Date()) }
            Button("Pick Date") { pickedResumeDate = Date(); presentSheet(.resumeDatePicker) }
            Button("Skip") { viewModel.resumeAndUpdateLastTouch(date: nil) }
            Button("Cancel", role: .cancel) {}
        case .deleteConfirm(let touch):
            Button("Delete", role: .destructive) { Haptics.medium(); viewModel.deleteTouch(touch) }
            Button("Cancel", role: .cancel) {}
        case .removeConfirm:
            Button("Remove", role: .destructive) { Haptics.medium(); removalRequested = true }
            Button("Cancel", role: .cancel) {}
        case .removeFailed:
            Button("OK", role: .cancel) {}
        }
    }

    private func alertMessage(for alert: PersonDetailAlert) -> Text {
        switch alert {
        case .resumePrompt: return Text("When did you last connect?")
        case .deleteConfirm: return Text("This can't be undone.")
        case .removeConfirm: return Text("This removes them and their history from Keep In Touch. You can undo for a few seconds.")
        case .removeFailed: return Text("Nothing was removed. Please try again.")
        }
    }

    // MARK: - Settings Action Handler

    private func handleSettingsAction(_ action: PersonSettingsAction) {
        switch action {
        case .changeCadence: presentSheet(.changeCadence)
        case .manageGroups: presentSheet(.manageGroups)
        case .resumePrompt: presentAlert(.resumePrompt)
        case .removeConfirm: presentAlert(.removeConfirm)
        case .birthdayEditor: presentSheet(.birthdayEditor)
        // Pro-gated SET actions. PersonSettingsSection shows a lock and routes
        // non-Pro taps to `.requestPaywall`, but we ALSO gate here so that when
        // an ex-Pro user is shown the active row (to keep clear/undo reachable —
        // never trap created data) any *set* path still requires Pro. Clear /
        // unpause / remove call the view model directly and stay free.
        case .reminderTimePicker:
            purchaseManager.isPro ? presentSheet(.reminderTimePicker) : presentPaywall("custom_notification_time")
        case .snoozeDatePicker(let d):
            if purchaseManager.isPro { pickedSnoozeDate = d; presentSheet(.snoozeDatePicker) } else { presentPaywall("snooze") }
        case .customDueDatePicker(let d):
            if purchaseManager.isPro { pickedCustomDueDate = d; presentSheet(.customDueDatePicker) } else { presentPaywall("custom_due_date") }
        case .requestPause:
            purchaseManager.isPro ? viewModel.togglePause() : presentPaywall("pause")
        case .requestPaywall(let source):
            presentPaywall(source)
        }
    }

    private func presentPaywall(_ source: String) {
        AnalyticsService.track("pro.gate_tapped", parameters: ["source": source])
        presentSheet(.paywall(source: source))
    }

    /// Settings rows can fire from the inline zone (walkthrough) or from the
    /// Contact Settings sheet; a sheet must present from whichever is on top.
    private func presentSheet(_ sheet: PersonDetailSheet) {
        if showContactSettings { settingsSheet = sheet } else { activeSheet = sheet }
    }

    private func presentAlert(_ alert: PersonDetailAlert) {
        if showContactSettings { settingsAlert = alert } else { activeAlert = alert }
    }

    private func closeSheet() {
        activeSheet = nil
        settingsSheet = nil
    }

    // MARK: - Date Picker Sheet Helper

    private func datePickerSheet(
        _ title: String,
        selection: Binding<Date>,
        components: DatePickerComponents = .date,
        useWheel: Bool = false,
        minDate: Date? = nil,
        onSave: @escaping () -> Void
    ) -> some View {
        NavigationStack {
            SwiftUI.Group {
                if useWheel {
                    DatePicker(title, selection: selection, displayedComponents: components)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                } else if let minDate {
                    DatePicker(title, selection: selection, in: minDate..., displayedComponents: components)
                        .datePickerStyle(.graphical)
                        .padding()
                } else {
                    DatePicker(title, selection: selection, displayedComponents: components)
                        .datePickerStyle(.graphical)
                        .padding()
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { closeSheet() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        onSave()
                        closeSheet()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: - Quick Actions

    private func open(_ action: QuickActionType) {
        switch action {
        case .message:
            let routing = PersonDetailViewModel.PhoneRouting.message(explicit: nil)
            guard let url = viewModel.routeAction(routing) else { return }
            executeQuickAction(url: url, routing: routing)
        case .call:
            guard let url = viewModel.routeAction(.call) else { return }
            executeQuickAction(url: url, routing: .call)
        case .email:
            guard let url = viewModel.openEmailAction() else { return }
            executeQuickAction(url: url, method: .email, onFailure: nil)
        }
    }

    /// Long-press → FaceTime from the Call card. No persistent preference.
    private func faceTime() {
        guard let url = viewModel.routeAction(.faceTime) else { return }
        executeQuickAction(
            url: url,
            method: .facetime,
            onFailure: { viewModel.quickActionMessage = "Whoops — couldn't open FaceTime on this device." }
        )
    }

    /// Explicit messenger pick from the long-press menu. The preference is
    /// persisted AFTER `openURL` succeeds — saving earlier would strand a
    /// sticky preference if the user cancels a downstream phone picker for
    /// a multi-phone contact. The multi-phone case is handled by the
    /// `routeActionWithValue` branch in the phone-picker dialog, which
    /// likewise persists only on accepted-true.
    private func openMessage(with messenger: PreferredMessenger) {
        let routing = PersonDetailViewModel.PhoneRouting.message(explicit: messenger)
        guard let url = viewModel.routeAction(routing) else { return }
        executeQuickAction(url: url, routing: routing)
    }

    /// Centralised "open URL, log touch on success, surface error on failure"
    /// flow shared by every quick-action entry point and the phone-picker
    /// dialog. The `routing` overload encapsulates messenger preference
    /// persistence + handleFailedMessengerOpen self-heal so callers don't
    /// have to reproduce that dance. The plain `method:` overload is for
    /// codepaths that don't need messenger preference handling (email + FaceTime).
    private func executeQuickAction(url: URL, routing: PersonDetailViewModel.PhoneRouting) {
        // Resolve the messenger ONCE — used for the self-heal target on failure.
        // The auto-logged TouchMethod is always `.text` for text-medium messengers
        // (#299 collapsed TouchMethod to medium-only); the which-app signal lives
        // on `Person.preferredMessenger`.
        let resolvedMessenger: PreferredMessenger? = {
            if case .message(let explicit) = routing { return explicit ?? viewModel.resolvedMessenger }
            return nil
        }()
        let method = routing.resolvedTouchMethod(defaultMessenger: viewModel.resolvedMessenger)
        let explicitMessenger: PreferredMessenger? = {
            if case .message(let explicit) = routing { return explicit }
            return nil
        }()
        openURL(url) { accepted in
            if accepted {
                if let explicitMessenger {
                    viewModel.setPreferredMessenger(explicitMessenger)
                }
                logTouchAndArmUndo(method: method)
            } else if let resolvedMessenger {
                viewModel.handleFailedMessengerOpen(messenger: resolvedMessenger)
            } else {
                viewModel.quickActionMessage = "Whoops — couldn't open that on this device."
            }
        }
    }

    private func executeQuickAction(url: URL, method: TouchMethod, onFailure: (() -> Void)?) {
        openURL(url) { accepted in
            if accepted {
                logTouchAndArmUndo(method: method)
            } else {
                onFailure?()
            }
        }
    }

    private func logTouchAndArmUndo(method: TouchMethod) {
        // Arm Undo only for the touch this tap saved. Drop any earlier pending
        // Undo first: if this save fails, the banner must not point at it (#369).
        dismissQuickActionUndo()
        guard let touch = viewModel.saveNewTouch(method: method, notes: nil, date: Date()) else {
            // The error toast sits behind this sheet, so say it here too.
            if !viewModel.isPreview { viewModel.quickActionMessage = "Couldn't log that connection." }
            return
        }
        // Success feedback only after the write (I2, #441).
        Haptics.light()
        pendingQuickActionTouch = touch
        pendingQuickActionMethod = method
    }

    private func quickActionUndoBanner(method: TouchMethod) -> some View {
        undoBanner(
            icon: "checkmark.circle.fill",
            text: "Logged \(method.displayName.lowercased()). Didn't connect?",
            color: DS.Colors.ink
        ) {
            if let touch = pendingQuickActionTouch { viewModel.deleteTouch(touch) }
            dismissQuickActionUndo()
        }
    }

    private func dismissQuickActionUndo() {
        quickActionUndoTimer?.cancel()
        quickActionUndoTimer = nil
        showQuickActionUndo = false
        pendingQuickActionMethod = nil
        pendingQuickActionTouch = nil
    }

    // MARK: - Undo Banner

    private func undoBanner(icon: String, text: String, color: Color, onUndo: @escaping () -> Void) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: icon).foregroundStyle(DS.Colors.onInk)
            Text(text).font(DS.Typography.metadata).foregroundStyle(DS.Colors.onInk)
            Spacer()
            Button("Undo") { Haptics.light(); onUndo() }
                .font(DS.Typography.metadata.weight(.semibold))
                .foregroundStyle(DS.Colors.onInk)
                .padding(.horizontal, DS.Spacing.sm)
                .padding(.vertical, DS.Spacing.xs)
                .background(DS.Colors.onInk.opacity(0.2))
                .clipShape(Capsule())
        }
        .padding(DS.Spacing.md)
        .background(color)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.top, DS.Spacing.sm)
    }

    // MARK: - Remove

    /// Removes now, closes the detail, and offers Undo on the Home toast
    /// (#406). Nothing is left pending on this view, so a swipe-down can
    /// neither lose nor force the removal.
    private func removeAndClose() {
        guard let removed = viewModel.removePerson() else {
            // The error toast would sit behind this sheet, so say it here.
            if !viewModel.isPreview { presentAlert(.removeFailed) }
            return
        }

        // Undo runs through the store the removal used.
        let useCase = viewModel.removalUseCase
        let message = Self.removedToastMessage(for: removed.person)
        SuccessToastManager.shared.show(message, actionTitle: "Undo") {
            do {
                try useCase.restore(removed)
            } catch {
                AppLogger.logError(error, category: AppLogger.viewModel, context: "PersonDetailView.undoRemove")
                ErrorToastManager.shared.show(AppError(message: "Couldn't restore this contact."))
            }
        }

        showContactSettings = false
        dismiss()
        Task { @MainActor in
            // Announce after the sheet's own screen change, which would cut it off.
            try? await Task.sleep(for: .milliseconds(600))
            AccessibilityNotification.Announcement("\(message). Undo available.").post()
        }
    }

    // MARK: - Helpers

    private func reminderTimeDate() -> Date {
        if let custom = viewModel.person.customBreachTime {
            return custom.toDate()
        }
        if let settings = dependencies.settingsRepository.fetch() {
            return settings.breachTimeOfDay.toDate()
        }
        return Date()
    }
}
