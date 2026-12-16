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
                Text("Notifications are off in iOS Settings")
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
                InfoLabel("Daily reminders", systemImage: "bell.fill")
            }

            if viewModel.effectiveNotificationsEnabled {
                Button {
                    showBreachTimePicker = true
                } label: {
                    HStack {
                        Text("Reminder time")
                        Spacer()
                        Text(viewModel.settings.breachTimeOfDay.formatted)
                            .foregroundStyle(DS.Colors.secondaryText)
                    }
                }
                .accessibilityLabel("Reminder time")
                .accessibilityValue(viewModel.settings.breachTimeOfDay.formatted)
                .accessibilityHint("Opens time picker")
                .padding(.leading, DS.Spacing.lg)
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
                InfoLabel("Weekly digest", systemImage: "bell.badge.fill")
            }
            .disabled(!viewModel.effectiveNotificationsEnabled)

            if viewModel.effectiveDigestEnabled {
                Button {
                    showDigestDayPicker = true
                } label: {
                    HStack {
                        Text("Digest day")
                        Spacer()
                        Text(viewModel.settings.digestDay.displayName)
                            .foregroundStyle(DS.Colors.secondaryText)
                    }
                }
                .accessibilityLabel("Digest day")
                .accessibilityValue(viewModel.settings.digestDay.displayName)
                .accessibilityHint("Opens day picker")
                .padding(.leading, DS.Spacing.lg)

                Button {
                    showDigestTimePicker = true
                } label: {
                    HStack {
                        Text("Digest time")
                        Spacer()
                        Text(viewModel.settings.digestTime.formatted)
                            .foregroundStyle(DS.Colors.secondaryText)
                    }
                }
                .accessibilityLabel("Digest time")
                .accessibilityValue(viewModel.settings.digestTime.formatted)
                .accessibilityHint("Opens time picker")
                .padding(.leading, DS.Spacing.lg)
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
                InfoLabel("Birthday reminders", systemImage: "birthday.cake")
            }

            if viewModel.effectiveBirthdayNotificationsEnabled {
                Button {
                    showBirthdayTimePicker = true
                } label: {
                    HStack {
                        Text("Birthday alert time")
                        Spacer()
                        Text(viewModel.settings.birthdayNotificationTime.formatted)
                            .foregroundStyle(DS.Colors.secondaryText)
                    }
                }
                .accessibilityLabel("Birthday alert time")
                .accessibilityValue(viewModel.settings.birthdayNotificationTime.formatted)
                .accessibilityHint("Opens time picker")
                .padding(.leading, DS.Spacing.lg)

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
                Label("Hide names in notifications", systemImage: "eye.slash")
            }
        }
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
