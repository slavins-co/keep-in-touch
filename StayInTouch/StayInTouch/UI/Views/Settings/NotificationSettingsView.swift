//
//  NotificationSettingsView.swift
//  KeepInTouch
//
//  Created by Codex on 3/10/26.
//

import SwiftUI

struct NotificationSettingsView: View {
    @ObservedObject var viewModel: SettingsViewModel
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @State private var showBreachTimePicker = false
    @State private var showBirthdayTimePicker = false
    @State private var showDigestTimePicker = false
    @State private var showDigestDayPicker = false
    @State private var workingTime = Date()

    var body: some View {
        List {
            systemDeniedSection
            connectionRemindersSection
            weeklyDigestSection
            birthdayRemindersSection
            privacySection
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.refreshAuthorization() }
        .onChange(of: scenePhase) { _, newPhase in
            // The user may have flipped the iOS Settings switch while we were away.
            if newPhase == .active {
                Task { await viewModel.refreshAuthorization() }
            }
        }
        .sheet(isPresented: $showBreachTimePicker) {
            timePickerSheet(
                title: "Alert time",
                time: viewModel.settings.breachTimeOfDay,
                onSave: { viewModel.setBreachTime($0) }
            )
        }
        .sheet(isPresented: $showBirthdayTimePicker) {
            timePickerSheet(
                title: "Birthday alert time",
                time: viewModel.settings.birthdayNotificationTime,
                onSave: { viewModel.setBirthdayNotificationTime($0) }
            )
        }
        .sheet(isPresented: $showDigestTimePicker) {
            timePickerSheet(
                title: "Digest time",
                time: viewModel.settings.digestTime,
                onSave: { viewModel.setDigestTime($0) }
            )
        }
        .sheet(isPresented: $showDigestDayPicker) {
            dayPickerSheet
        }
        .alert("Notifications are off", isPresented: $viewModel.showNotificationsSettingsAlert) {
            Button("Open Settings") {
                openNotificationSettings()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Enable notifications in iOS Settings to receive alerts.")
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private var systemDeniedSection: some View {
        if viewModel.notificationsDeniedInSystem {
            Section {
                Button("Open Settings") { openNotificationSettings() }
                    .accessibilityLabel("Open Settings")
                    .accessibilityHint("Opens iOS Settings to turn notifications on")
            } footer: {
                Text("Notifications are off in iOS Settings.")
            }
        }
    }

    private func openNotificationSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            openURL(url)
        }
    }

    private var connectionRemindersSection: some View {
        Section("Connection reminders") {
            Toggle(isOn: Binding(
                get: { viewModel.effectiveNotificationsEnabled },
                set: { newValue in
                    Task { await viewModel.setNotificationsEnabled(newValue) }
                }
            )) {
                InfoLabel("Daily reminders", systemImage: "bell")
            }

            if viewModel.effectiveNotificationsEnabled {
                valueButton("Reminder time", value: viewModel.settings.breachTimeOfDay.formatted, hint: "Opens time picker") {
                    showBreachTimePicker = true
                }
            }

            Picker("Reminder grouping", selection: Binding(
                get: { viewModel.settings.notificationGrouping },
                set: { viewModel.setNotificationGrouping($0) }
            )) {
                ForEach(NotificationGrouping.allCases, id: \.self) { option in
                    Text(option.displayName).tag(option)
                }
            }

            Toggle(isOn: Binding(
                get: { viewModel.settings.badgeCountShowDueSoon },
                set: { viewModel.setBadgeCountShowDueSoon($0) }
            )) {
                Text("Include due soon in badge")
            }
        }
    }

    private var weeklyDigestSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { viewModel.effectiveDigestEnabled },
                set: { newValue in
                    Task { await viewModel.setDigestEnabled(newValue) }
                }
            )) {
                InfoLabel("Weekly digest", systemImage: "bell.badge")
            }
            .disabled(!viewModel.effectiveNotificationsEnabled)

            if viewModel.effectiveDigestEnabled {
                valueButton("Digest day", value: viewModel.settings.digestDay.displayName, hint: "Opens day picker") {
                    showDigestDayPicker = true
                }

                valueButton("Digest time", value: viewModel.settings.digestTime.formatted, hint: "Opens time picker") {
                    showDigestTimePicker = true
                }
            }
        } header: {
            Text("Weekly digest")
        } footer: {
            // Only when the user turned Daily Reminders off; a system denial
            // has its own Open Settings section.
            if !viewModel.settings.notificationsEnabled {
                Text("Turn on daily reminders to get the weekly digest.")
            }
        }
    }

    private var birthdayRemindersSection: some View {
        Section("Birthday reminders") {
            Toggle(isOn: Binding(
                get: { viewModel.effectiveBirthdayNotificationsEnabled },
                set: { newValue in
                    Task { await viewModel.setBirthdayNotificationsEnabled(newValue) }
                }
            )) {
                InfoLabel("Birthday reminders", systemImage: Symbols.birthday)
            }

            if viewModel.effectiveBirthdayNotificationsEnabled {
                valueButton("Birthday alert time", value: viewModel.settings.birthdayNotificationTime.formatted, hint: "Opens time picker") {
                    showBirthdayTimePicker = true
                }

                Toggle(isOn: Binding(
                    get: { viewModel.settings.birthdayIgnoreSnoozePause },
                    set: { viewModel.setBirthdayIgnoreSnoozePause($0) }
                )) {
                    Text("Include snoozed and paused")
                }
                .accessibilityLabel("Include snoozed and paused contacts")
                .accessibilityHint("Sends birthday reminders even for snoozed or paused contacts")
                .padding(.leading, DS.Spacing.lg)
            }
        }
    }

    private var privacySection: some View {
        Section("Privacy") {
            Toggle(isOn: Binding(
                get: { viewModel.settings.hideContactNamesInNotifications },
                set: { viewModel.setHideContactNamesInNotifications($0) }
            )) {
                InfoLabel("Hide names in notifications", systemImage: "eye.slash")
            }
        }
    }

    // MARK: - Rows

    /// A sub-setting that opens a picker: the label in `text`, the value in
    /// `secondaryText`; at accessibility sizes the value drops under the
    /// label instead of breaking words beside it (P25).
    private func valueButton(_ title: String, value: String, hint: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            LabeledContent {
                Text(value)
                    .foregroundStyle(DS.Colors.secondaryText)
            } label: {
                Text(title)
                    .foregroundStyle(DS.Colors.primaryText)
            }
            .labeledContentStyle(SettingsValueStyle(minHeight: nil))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
        .padding(.leading, DS.Spacing.lg)
    }

    // MARK: - Picker Sheets

    private func timePickerSheet(title: String, time: LocalTime, onSave: @escaping (LocalTime) -> Void) -> some View {
        NavigationStack {
            DatePicker(
                title,
                selection: $workingTime,
                displayedComponents: .hourAndMinute
            )
            .datePickerStyle(.wheel)
            .labelsHidden()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismissSheets() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        onSave(LocalTime.from(date: workingTime))
                        dismissSheets()
                    }
                }
            }
            .onAppear { workingTime = time.toDate() }
        }
        .presentationDetents([.medium])
    }

    private var dayPickerSheet: some View {
        NavigationStack {
            List(DayOfWeek.allCases, id: \.self) { day in
                Button {
                    viewModel.setDigestDay(day)
                    showDigestDayPicker = false
                } label: {
                    HStack {
                        Text(day.displayName)
                        Spacer()
                        if viewModel.settings.digestDay == day {
                            Image(systemName: "checkmark")
                                .foregroundStyle(DS.Colors.accent)
                        }
                    }
                }
            }
            .navigationTitle("Digest day")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { showDigestDayPicker = false }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func dismissSheets() {
        showBreachTimePicker = false
        showBirthdayTimePicker = false
        showDigestTimePicker = false
    }
}
