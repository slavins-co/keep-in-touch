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
    @Environment(\.showsNicknames) private var showsNicknames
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
    /// Editors opened from Contact Settings push inside its stack (P20).
    @State private var settingsPath: [ContactSettingsRoute] = []

    // The postmark landing (P37): true while it plays; the count drives the
    // impact haptic at contact.
    @State private var postmarkIsLanding = false
    @State private var landingHapticCount = 0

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

    // The touch a quick action just logged; its Undo toast shows on return.
    @State private var pendingQuickActionTouch: TouchEvent?
    /// The quick-action Undo toast on screen or waiting, so a newer quick
    /// action can take it back (#369).
    @State private var quickActionToastID: UUID?
    /// The name in the title block is on screen; the inline navigation
    /// title shows only once it has scrolled away (P17).
    @State private var isNameVisible = true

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

    static func removedToastMessage(for person: Person, showsNicknames: Bool) -> String {
        "Removed \(person.shownName(showsNicknames: showsNicknames))"
    }

    /// A confirmed removal waits until no alert is up: dismissing the sheet,
    /// or presenting the failure alert, under a closing alert can be dropped.
    static func isRemovalReady(requested: Bool, alert: PersonDetailAlert?, settingsAlert: PersonDetailAlert?) -> Bool {
        requested && alert == nil && settingsAlert == nil
    }

    var body: some View {
        ScrollViewReader { scrollProxy in
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.block) {
                    // Title block and status (P17)
                    PersonHeroSection(
                        viewModel: viewModel,
                        onBirthdayEdit: { activeSheet = .birthdayEditor },
                        onResumePrompt: { activeAlert = .resumePrompt },
                        onRemoveConfirm: { activeAlert = .removeConfirm },
                        onLinkContact: {
                            ContactPickerPresenter.present { cnIdentifier in
                                viewModel.relinkContact(cnIdentifier: cnIdentifier)
                            }
                        },
                        onNameVisibilityChange: { isNameVisible = $0 },
                        postmarkIsLanding: postmarkIsLanding
                    )
                    .tutorialAnchor(TutorialAnchor.personHero)
                    .tutorialScrollID(TutorialAnchor.personHero, isPreview: viewModel.isPreview)

                    PersonQuickActionsBar(
                        viewModel: viewModel,
                        onQuickAction: { open($0) },
                        onMessageWith: { openMessage(with: $0) },
                        onFaceTime: { faceTime() }
                    )
                    // Quick actions are off while the contact is unavailable (I4).
                    .disabled(viewModel.person.contactUnavailable)
                    .tutorialAnchor(TutorialAnchor.personQuickActions)
                    .tutorialScrollID(TutorialAnchor.personQuickActions, isPreview: viewModel.isPreview)

                    // "For next time" and the ledger (P19)
                    PersonConversationContextCard(viewModel: viewModel)
                        .tutorialAnchor(TutorialAnchor.personNextTouchNotes)
                        .tutorialScrollID(TutorialAnchor.personNextTouchNotes, isPreview: viewModel.isPreview)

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
                        PersonSettingsSection(
                            viewModel: viewModel,
                            settingsExpanded: $settingsExpanded,
                            onAction: { handleSettingsAction($0) }
                        )
                    }
                }
                .padding(.horizontal, DS.Spacing.xxl)
                .padding(.top, DS.Spacing.sm)
                .padding(.bottom, DS.Spacing.xxl)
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
        // Inside the Log bar's safe area, so the toast sits above the button.
        .toastHost()
        .personDetailBottomBar { logConnectionButton }
        .navigationTitle(viewModel.person.shownName(showsNicknames: showsNicknames))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { detailToolbar }
        .sheet(item: $activeSheet, onDismiss: startPendingLanding) { sheet in
            sheetContent(for: sheet)
        }
        // One log, one haptic: this impact replaces the success haptic (P37).
        .sensoryFeedback(.impact(weight: .medium), trigger: landingHapticCount)
        .sheet(isPresented: $showContactSettings, onDismiss: { settingsSheet = nil; settingsAlert = nil; settingsPath = [] }) {
            contactSettingsSheet
        }
        .detailPrompts($activeAlert, title: promptTitle(for:), actions: alertActions(for:), message: alertMessage(for:))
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
        .onChange(of: viewModel.quickActionMessage) { _, message in
            guard let message else { return }
            ToastCenter.shared.showError(AppError(message: message))
            viewModel.quickActionMessage = nil
        }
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
            if newPhase == .active, let touch = pendingQuickActionTouch {
                pendingQuickActionTouch = nil
                showQuickActionUndo(for: touch)
            }
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var detailToolbar: some ToolbarContent {
        // The navigation title stays for VoiceOver and the app switcher;
        // the bar shows the name only once the title block's has scrolled
        // away, so the screen never says it twice (P17).
        ToolbarItem(placement: .principal) {
            Text(viewModel.person.shownName(showsNicknames: showsNicknames))
                .font(DS.Typography.button)
                .lineLimit(1)
                .opacity(isNameVisible ? 0 : 1)
                .motion(Motion.fade, value: isNameVisible)
                .accessibilityHidden(isNameVisible)
        }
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
            // No Dynamic Type cap; wraps to two lines rather than truncating.
            Text("Log a connection")
                .font(DS.Typography.button)
                .foregroundStyle(DS.Colors.onInk)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .accessibilityLabel("Log connection with \(viewModel.person.shownName(showsNicknames: showsNicknames))")
        .tutorialAnchor(TutorialAnchor.personLogTouch)
        // 24 pt page margin; 8 pt above and below the 50 pt capsule, which
        // the detail toast's 74 pt clearance counts on (DESIGN.md Toasts).
        .padding(.horizontal, DS.Spacing.xxl)
        .padding(.vertical, DS.Spacing.sm)
    }

    // MARK: - Contact Settings Sheet

    private var contactSettingsSheet: some View {
        NavigationStack(path: $settingsPath) {
            PersonSettingsSection(
                viewModel: viewModel,
                settingsExpanded: .constant(true),
                onAction: { handleSettingsAction($0) },
                collapsible: false
            )
            .navigationTitle("Contact settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showContactSettings = false }
                        .accessibilityLabel("Close contact settings")
                }
            }
            .navigationDestination(for: ContactSettingsRoute.self) { route in
                settingsDestination(route)
            }
        }
        .tint(DS.Colors.ink)
        // Only the paywall is still a sheet over this one.
        .sheet(item: $settingsSheet) { sheet in
            sheetContent(for: sheet)
        }
        .detailPrompts($settingsAlert, title: promptTitle(for:), actions: alertActions(for:), message: alertMessage(for:))
        // Over this sheet too, since the detail's host sits behind it.
        .toastHost()
        .environmentObject(purchaseManager)
    }

    // MARK: - Contact Settings Destinations

    /// The editors pushed inside Contact Settings (P20). Each saves through
    /// the same view-model call its sheet used, then pops.
    @ViewBuilder
    private func settingsDestination(_ route: ContactSettingsRoute) -> some View {
        switch route {
        case .frequency:
            CadencePickerSheet(cadences: viewModel.cadences, selectedId: viewModel.person.cadenceId,
                               isPushed: true, onSelect: { viewModel.changeCadence(to: $0) })
        case .groups:
            GroupManagerSheet(groups: viewModel.groups, selectedIds: Set(viewModel.person.groupIds), isPushed: true,
                              onAdd: { viewModel.addGroup($0) }, onRemove: { viewModel.removeGroup($0) },
                              onNewGroup: { settingsPath.append(.newGroup) })
        case .newGroup:
            GroupEditorSheet(group: nil, existingNames: viewModel.groups.map(\.name),
                             defaultSortOrder: viewModel.groups.count, isPushed: true,
                             onSave: { _ = viewModel.createGroup($0) }, onCancel: {})
        case .birthday:
            BirthdayEditorSheet(birthday: viewModel.displayBirthday, isPushed: true,
                                onSave: { viewModel.setBirthday($0); popSettings() },
                                onClear: { viewModel.setBirthday(nil); popSettings() })
        case .reminderTime:
            datePickerScreen("Reminder time", selection: $workingReminderTime, components: .hourAndMinute, useWheel: true) {
                viewModel.setCustomBreachTime(LocalTime.from(date: workingReminderTime))
            }.onAppear { workingReminderTime = reminderTimeDate() }
        case .snoozeDate:
            datePickerScreen("Snooze until", selection: $pickedSnoozeDate, minDate: Date()) { viewModel.snooze(until: pickedSnoozeDate) }
        case .customDueDate:
            datePickerScreen("Due date", selection: $pickedCustomDueDate, minDate: Date()) { viewModel.setCustomDueDate(pickedCustomDueDate) }
        case .resumeDate:
            datePickerScreen("Last connection", selection: $pickedResumeDate) { viewModel.resumeAndUpdateLastTouch(date: pickedResumeDate) }
        }
    }

    private func popSettings() {
        if !settingsPath.isEmpty { settingsPath.removeLast() }
    }

    // MARK: - Sheet Content

    @ViewBuilder
    private func sheetContent(for sheet: PersonDetailSheet) -> some View {
        switch sheet {
        case .logTouch:
            LogTouchModal(person: viewModel.person) { method, notes, date, timeOfDay in
                // Close only after a successful save; otherwise the sheet stays
                // open with the typed notes and says so (#369).
                guard viewModel.logTouchFromSheet(method: method, notes: notes, date: date, timeOfDay: timeOfDay) else {
                    return false
                }
                // The landing and its haptic start once the sheet has closed.
                closeSheet()
                return true
            }
        case .editTouch(let touch):
            EditTouchModal(person: viewModel.person, touch: touch, onSave: { method, notes, timeOfDay in
                viewModel.updateTouch(touch, method: method, notes: notes, timeOfDay: timeOfDay); closeSheet()
            }, onDelete: { viewModel.deleteTouch(touch); closeSheet() })
        case .changeCadence:
            CadencePickerSheet(cadences: viewModel.cadences, selectedId: viewModel.person.cadenceId,
                             onSelect: { viewModel.changeCadence(to: $0) }).presentationDetents([.medium])
        case .manageGroups:
            GroupManagerSheet(groups: viewModel.groups, selectedIds: Set(viewModel.person.groupIds),
                            onAdd: { viewModel.addGroup($0) }, onRemove: { viewModel.removeGroup($0) }).presentationDetents([.medium])
        case .resumeDatePicker:
            datePickerSheet("Last connection", selection: $pickedResumeDate) { viewModel.resumeAndUpdateLastTouch(date: pickedResumeDate) }
        case .reminderTimePicker:
            datePickerSheet("Reminder time", selection: $workingReminderTime, components: .hourAndMinute, useWheel: true) {
                viewModel.setCustomBreachTime(LocalTime.from(date: workingReminderTime))
            }.onAppear { workingReminderTime = reminderTimeDate() }
        case .snoozeDatePicker:
            datePickerSheet("Snooze until", selection: $pickedSnoozeDate, minDate: Date()) { viewModel.snooze(until: pickedSnoozeDate) }
        case .customDueDatePicker:
            datePickerSheet("Due date", selection: $pickedCustomDueDate, minDate: Date()) { viewModel.setCustomDueDate(pickedCustomDueDate) }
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
            ForEach(ResumeChoice.allCases) { choice in
                Button(choice.title) { resume(choice) }
            }
            Button("Cancel", role: .cancel) {}
        case .deleteConfirm(let touch):
            Button("Delete connection", role: .destructive) {
                Haptics.medium()
                // The postmark swaps back with a fade (P37).
                withAnimation(Motion.fade) { viewModel.deleteTouch(touch) }
            }
            Button("Cancel", role: .cancel) {}
        case .removeConfirm:
            Button("Remove from Keep In Touch", role: .destructive) { Haptics.medium(); removalRequested = true }
            Button("Cancel", role: .cancel) {}
        case .removeFailed:
            Button("OK", role: .cancel) {}
        }
    }

    private func promptTitle(for alert: PersonDetailAlert) -> String {
        alert.title(personName: viewModel.person.shownName(showsNicknames: showsNicknames))
    }

    @ViewBuilder
    private func alertMessage(for alert: PersonDetailAlert) -> some View {
        switch alert {
        case .resumePrompt: EmptyView()
        case .deleteConfirm: Text("This can't be undone.")
        case .removeConfirm: Text("This removes them and their history from Keep In Touch. You can undo for a few seconds.")
        case .removeFailed: Text("Nothing was removed. Please try again.")
        }
    }

    private func resume(_ choice: ResumeChoice) {
        switch choice {
        case .today: viewModel.resumeAndUpdateLastTouch(date: Date())
        case .pickDate: pickedResumeDate = Date(); presentSheet(.resumeDatePicker)
        case .skip: viewModel.resumeAndUpdateLastTouch(date: nil)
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
    /// Contact Settings sheet. In the sheet an editor pushes inside it (P20);
    /// only the paywall is still a sheet on the sheet.
    private func presentSheet(_ sheet: PersonDetailSheet) {
        guard showContactSettings else {
            activeSheet = sheet
            return
        }
        if let route = sheet.contactSettingsRoute {
            // A quick double tap must not push the same editor twice.
            if settingsPath.last != route { settingsPath.append(route) }
        } else {
            settingsSheet = sheet
        }
    }

    private func presentAlert(_ alert: PersonDetailAlert) {
        if showContactSettings { settingsAlert = alert } else { activeAlert = alert }
    }

    /// P37: once the log sheet has closed, the new postmark lands. The haptic
    /// fires when the spring is logically complete, at contact.
    private func startPendingLanding() {
        guard viewModel.hasPendingLanding else { return }
        postmarkIsLanding = true
        withAnimation(
            PostmarkLanding.animation(reduceMotion: reduceMotion),
            completionCriteria: .logicallyComplete
        ) {
            _ = viewModel.startPendingLanding()
        } completion: {
            postmarkIsLanding = false
            landingHapticCount += 1
        }
    }

    private func closeSheet() {
        activeSheet = nil
        settingsSheet = nil
    }

    // MARK: - Date Picker Helpers

    @ViewBuilder
    private func datePicker(
        _ title: String,
        selection: Binding<Date>,
        components: DatePickerComponents,
        useWheel: Bool,
        minDate: Date?
    ) -> some View {
        if useWheel {
            DatePicker(title, selection: selection, displayedComponents: components)
                .datePickerStyle(.wheel)
                .labelsHidden()
        } else if let minDate {
            DatePicker(title, selection: selection, in: minDate..., displayedComponents: components)
                .datePickerStyle(.graphical)
        } else {
            DatePicker(title, selection: selection, displayedComponents: components)
                .datePickerStyle(.graphical)
        }
    }

    private func datePickerSheet(
        _ title: String,
        selection: Binding<Date>,
        components: DatePickerComponents = .date,
        useWheel: Bool = false,
        minDate: Date? = nil,
        onSave: @escaping () -> Void
    ) -> some View {
        NavigationStack {
            datePicker(title, selection: selection, components: components, useWheel: useWheel, minDate: minDate)
                .padding(useWheel ? 0 : DS.Spacing.lg)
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

    /// A date picker pushed inside Contact Settings (P20): Back cancels,
    /// Save saves and pops.
    private func datePickerScreen(
        _ title: String,
        selection: Binding<Date>,
        components: DatePickerComponents = .date,
        useWheel: Bool = false,
        minDate: Date? = nil,
        onSave: @escaping () -> Void
    ) -> some View {
        Form {
            datePicker(title, selection: selection, components: components, useWheel: useWheel, minDate: minDate)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    onSave()
                    popSettings()
                }
            }
        }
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
            onFailure: { viewModel.quickActionMessage = "Couldn't open FaceTime on this device." }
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
                viewModel.quickActionMessage = "Couldn't open that on this device."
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
        // Undo first: if this save fails, the toast must not point at it (#369).
        pendingQuickActionTouch = nil
        if let id = quickActionToastID {
            ToastCenter.shared.withdraw(id)
            quickActionToastID = nil
        }
        guard let touch = viewModel.saveNewTouch(method: method, notes: nil, date: Date()) else {
            if !viewModel.isPreview { viewModel.quickActionMessage = "Couldn't log that connection." }
            return
        }
        // Success feedback only after the write (I2, #441).
        Haptics.light()
        pendingQuickActionTouch = touch
    }

    /// The quick action's Undo, shown on return from the other app. It
    /// deletes exactly the touch that action logged (I4).
    private func showQuickActionUndo(for touch: TouchEvent) {
        quickActionToastID = ToastCenter.shared.show(
            Self.quickActionUndoMessage(for: touch.method),
            actionTitle: "Undo"
        ) { [viewModel] in
            Haptics.light()
            withAnimation(Motion.fade) { viewModel.deleteTouch(touch) }
        }
    }

    static func quickActionUndoMessage(for method: TouchMethod) -> String {
        "Logged \(method.displayName.lowercased()). Didn't connect?"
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
        let message = Self.removedToastMessage(for: removed.person, showsNicknames: showsNicknames)
        ToastCenter.shared.show(message, actionTitle: "Undo") {
            do {
                try useCase.restore(removed)
            } catch {
                AppLogger.logError(error, category: AppLogger.viewModel, context: "PersonDetailView.undoRemove")
                ToastCenter.shared.showError(AppError(message: "Couldn't restore this contact."))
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
