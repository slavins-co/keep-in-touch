//
//  PersonSettingsSection.swift
//  KeepInTouch
//

import SwiftUI

struct PersonSettingsSection: View {
    @ObservedObject var viewModel: PersonDetailViewModel
    @Binding var settingsExpanded: Bool
    var onAction: (PersonSettingsAction) -> Void
    /// True for the inline, collapsible zone (walkthrough preview). False when
    /// the rows fill the Contact Settings sheet (#406, P20): a system `Form`,
    /// no gear header, and no Remove row because Remove lives in the detail
    /// toolbar's menu.
    var collapsible: Bool = true
    @Environment(\.dependencies) private var dependencies
    @Environment(\.showsNicknames) private var showsNicknames
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var purchaseManager: PurchaseManager

    var body: some View {
        if collapsible {
            collapsibleBody
        } else {
            formBody
        }
    }

    // MARK: - Contact Settings sheet (P20)

    private var formBody: some View {
        Form {
            Section {
                frequencyRow
                customDueDateRows
            }

            Section {
                detailsRows
            } header: {
                sectionHeader(ContactSettingsText.detailsHeader)
            }

            Section {
                trackingRows
            } header: {
                sectionHeader(ContactSettingsText.trackingHeader)
            }
        }
        .labeledContentStyle(SettingsValueStyle(minHeight: nil))
        .tint(DS.Colors.ink)
    }

    // MARK: - Inline zone (walkthrough)

    private var collapsibleBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Collapsible header
            Button {
                MotionPolicy.withMotion(
                    Motion.quick,
                    reduceMotion: reduceMotion,
                    fadeWhenReduced: true
                ) {
                    settingsExpanded.toggle()
                }
            } label: {
                HStack(spacing: DS.Spacing.sm) {
                    Image(systemName: "gearshape")
                        .foregroundStyle(DS.Colors.settingsGearIcon)
                    Text("Contact settings")
                        .font(DS.Typography.settingsHeaderTitle)
                        .foregroundStyle(DS.Colors.settingsTitle)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DS.Colors.settingsChevron)
                        .rotationEffect(.degrees(settingsExpanded ? 0 : -90))
                        .motion(Motion.quick, value: settingsExpanded)
                }
                .padding(.vertical, DS.Spacing.md)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Contact settings")
            .accessibilityHint(settingsExpanded ? "Collapses settings" : "Expands settings")
            .tutorialAnchor(TutorialAnchor.personMenuButton)
            .tutorialScrollID(TutorialAnchor.personMenuButton, isPreview: viewModel.isPreview)

            if settingsExpanded {
                inlineContent
                    .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.opacity.combined(with: .slide))
            }
        }
        .padding(.vertical, DS.Spacing.md)
    }

    /// The same rows as the sheet, in cards on the detail page (a `Form`
    /// can't sit inside the detail's ScrollView).
    private var inlineContent: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            settingsCard {
                frequencyRow
                customDueDateRows
            }
            .tutorialAnchor(TutorialAnchor.personCadenceRow)
            .tutorialScrollID(TutorialAnchor.personCadenceRow, isPreview: viewModel.isPreview)

            sectionHeader(ContactSettingsText.detailsHeader)
            settingsCard { detailsRows }

            sectionHeader(ContactSettingsText.trackingHeader)
            settingsCard { trackingRows }

            settingsRowRemoveContact
        }
        .labeledContentStyle(SettingsValueStyle(minHeight: DS.Spacing.menuRowHeight))
        .tint(DS.Colors.ink)
    }

    /// A Form row is already at least 44 pt; the inline cards set their own.
    private var rowMinHeight: CGFloat? {
        collapsible ? DS.Spacing.menuRowHeight : nil
    }

    // MARK: - Row groups

    @ViewBuilder
    private var detailsRows: some View {
        birthdayRow
        if viewModel.displayBirthday != nil {
            birthdayNotificationsRow
        }
        groupsRow
    }

    @ViewBuilder
    private var trackingRows: some View {
        notificationTimeRow
        snoozeRows
        muteRow
        pauseRow
        if viewModel.person.customBreachTime != nil {
            actionRow("Restore defaults", hint: "Clears the custom time and unmutes") {
                viewModel.restoreNotificationDefaults()
            }
        }
    }

    // MARK: - Rows

    private var frequencyRow: some View {
        pushRow("Frequency", hint: "Opens frequency options", action: { onAction(.changeCadence) }) {
            valueText(viewModel.cadence?.name ?? "Not set")
        }
    }

    // Pro-gated rows (I52): free users see "Pro" and tapping opens the
    // paywall. A value that is already set keeps its active row so a free or
    // refunded user can still see and clear it (I53); setting a new value is
    // gated again in the action handler.

    @ViewBuilder
    private var customDueDateRows: some View {
        let dueDate = viewModel.person.customDueDate
        switch ContactSettingsGate.rowMode(isPro: purchaseManager.isPro, hasValue: dueDate != nil) {
        case .locked:
            lockedRow("Set a reminder date", source: "custom_due_date")
        case .active:
            if let dueDate {
                LabeledContent {
                    valueText(dueDate.shortDisplay())
                } label: {
                    rowLabel("Set a reminder date")
                }
                actionRow("Clear reminder date", hint: "Goes back to the frequency's due date") {
                    viewModel.clearCustomDueDate()
                }
            } else {
                pushRow("Set a reminder date", hint: "Opens a date picker", action: {
                    onAction(.customDueDatePicker(initialDate: .defaultSnoozeStartDate))
                }) {
                    valueText("Not set")
                }
            }
        }
    }

    @ViewBuilder
    private var notificationTimeRow: some View {
        switch ContactSettingsGate.rowMode(
            isPro: purchaseManager.isPro,
            hasValue: viewModel.person.customBreachTime != nil
        ) {
        case .locked:
            lockedRow("Custom notification time", source: "custom_notification_time")
        case .active:
            pushRow("Custom notification time", hint: "Opens a time picker", action: { onAction(.reminderTimePicker) }) {
                valueText(reminderTimeLabel()).monospacedDigit()
            }
        }
    }

    @ViewBuilder
    private var snoozeRows: some View {
        switch ContactSettingsGate.snoozeMode(isPro: purchaseManager.isPro, isSnoozed: viewModel.person.isSnoozed()) {
        case .locked:
            lockedRow("Snooze", source: "snooze")
        case .snoozed:
            if let until = viewModel.person.snoozedUntil {
                LabeledContent {
                    valueText(ContactSettingsText.snoozedUntil(until))
                } label: {
                    rowLabel("Snoozed")
                }
            }
            // Removing a snooze is always free (I11, I53).
            actionRow("Remove snooze", hint: "Ends the snooze") { viewModel.clearSnooze() }
        case .presets:
            snoozeMenu
        }
    }

    /// Pro, not snoozed: one row opening the presets (I11: 3, 7 or 14 days,
    /// or a date from today).
    private var snoozeMenu: some View {
        Menu {
            ForEach(SnoozePreset.allCases) { preset in
                Button(preset.title) { viewModel.snooze(until: preset.date()) }
            }
            Button(ContactSettingsText.pickADate, systemImage: "calendar") {
                onAction(.snoozeDatePicker(initialDate: .defaultSnoozeStartDate))
            }
        } label: {
            LabeledContent {
                HStack(spacing: DS.Spacing.xs) {
                    valueText("Off")
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(DS.Colors.secondaryText)
                        .accessibilityHidden(true)
                }
            } label: {
                rowLabel("Snooze")
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Snooze")
        .accessibilityValue("Off")
        .accessibilityHint("Shows snooze lengths")
    }

    private var birthdayRow: some View {
        pushRow("Birthday", hint: "Opens birthday editor", action: { onAction(.birthdayEditor) }) {
            VStack(alignment: .trailing, spacing: 2) {
                valueText(viewModel.displayBirthday?.formatted ?? "Add")
                if viewModel.person.birthday == nil && viewModel.contactBirthday != nil {
                    Text("from Contacts")
                        .font(DS.Typography.caption)
                        .foregroundStyle(DS.Colors.secondaryText)
                }
            }
        }
    }

    private var birthdayNotificationsRow: some View {
        Toggle(isOn: Binding(
            get: { viewModel.person.birthdayNotificationsEnabled },
            set: { viewModel.setBirthdayNotificationsEnabled($0) }
        )) {
            rowLabel("Birthday notifications")
        }
        .frame(minHeight: rowMinHeight)
        .accessibilityLabel("Birthday notifications for \(viewModel.person.shownName(showsNicknames: showsNicknames))")
        .accessibilityHint("Sends a reminder on this contact's birthday")
    }

    private var groupsRow: some View {
        pushRow("Groups", hint: "Opens group manager", action: { onAction(.manageGroups) }) {
            HStack(spacing: DS.Spacing.sm) {
                if let first = personGroups.first {
                    GroupDot(colorHex: first.colorHex)
                }
                valueText(ContactSettingsText.groupsSummary(personGroups))
            }
        }
    }

    private var muteRow: some View {
        Toggle(isOn: Binding(
            get: { viewModel.person.notificationsMuted },
            set: { viewModel.setNotificationsMuted($0) }
        )) {
            rowLabel("Mute notifications")
        }
        .frame(minHeight: rowMinHeight)
    }

    @ViewBuilder
    private var pauseRow: some View {
        // Active (toggle) when Pro OR already paused, so unpause stays free for an
        // ex-Pro user. Pausing a not-paused contact is gated in the handler.
        switch ContactSettingsGate.rowMode(isPro: purchaseManager.isPro, hasValue: viewModel.person.isPaused) {
        case .locked:
            lockedRow("Pause tracking", source: "pause")
        case .active:
            Toggle(isOn: Binding(
                get: { viewModel.person.isPaused },
                set: { newValue in
                    onAction(newValue ? .requestPause : .resumePrompt)
                }
            )) {
                rowLabel("Pause tracking")
            }
            .frame(minHeight: rowMinHeight)
        }
    }

    private var settingsRowRemoveContact: some View {
        Button { onAction(.removeConfirm) } label: {
            Text("Remove contact")
                .font(DS.Typography.settingsRowLabel)
                .foregroundStyle(DS.Colors.settingsRemoveText)
                .frame(maxWidth: .infinity, alignment: .center)
                .frame(minHeight: DS.Spacing.menuRowHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove \(viewModel.person.shownName(showsNicknames: showsNicknames))")
        .accessibilityHint("Confirms removal")
    }

    // MARK: - Row builders

    /// A row that opens an editor pushed inside the sheet: label, value in
    /// `secondaryText`, a chevron. A button rather than a NavigationLink so
    /// the action handler can still gate Pro (I53).
    private func pushRow<Value: View>(
        _ title: String,
        hint: String,
        action: @escaping () -> Void,
        @ViewBuilder value: () -> Value
    ) -> some View {
        Button(action: action) {
            LabeledContent {
                HStack(spacing: DS.Spacing.xs) {
                    value()
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(DS.Colors.tertiaryText)
                        .accessibilityHidden(true)
                }
            } label: {
                rowLabel(title)
            }
            .contentShape(Rectangle())
        }
        .accessibilityHint(hint)
    }

    /// A full-height row whose title is the action, in ink: Remove snooze,
    /// Clear reminder date, Restore defaults.
    private func actionRow(_ title: String, hint: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DS.Typography.settingsRowLabel)
                .foregroundStyle(DS.Colors.ink)
                .frame(maxWidth: .infinity, minHeight: rowMinHeight, alignment: .leading)
                .contentShape(Rectangle())
        }
        .accessibilityHint(hint)
    }

    /// A Pro-only row: "Pro" as the value with the lock as a supplement.
    /// Opens the paywall, as before.
    private func lockedRow(_ title: String, source: String) -> some View {
        Button {
            onAction(.requestPaywall(source: source))
        } label: {
            LabeledContent {
                HStack(spacing: DS.Spacing.xs) {
                    Image(systemName: Symbols.lock)
                        .imageScale(.small)
                        .accessibilityHidden(true)
                    Text(ContactSettingsText.lockedValue)
                }
                .foregroundStyle(DS.Colors.secondaryText)
            } label: {
                rowLabel(title)
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel(title)
        .accessibilityValue(ContactSettingsText.lockedAccessibilityValue)
        .accessibilityHint("Unlocks with Pro")
    }

    private func rowLabel(_ title: String) -> some View {
        Text(title)
            .font(DS.Typography.settingsRowLabel)
            .foregroundStyle(DS.Colors.primaryText)
    }

    private func valueText(_ text: String) -> Text {
        Text(text)
            .font(DS.Typography.settingsRowLabel)
            .foregroundStyle(DS.Colors.secondaryText)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(DS.Typography.sectionLabel)
            .foregroundStyle(DS.Colors.secondaryText)
            .textCase(nil)
    }

    // MARK: - Helpers

    private var personGroups: [Group] {
        viewModel.groups.filter { viewModel.person.groupIds.contains($0.id) }
    }

    private func reminderTimeLabel() -> String {
        if let custom = viewModel.person.customBreachTime {
            return custom.formatted
        }
        if let settings = dependencies.settingsRepository.fetch() {
            return settings.breachTimeOfDay.formatted
        }
        return "Default"
    }

    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(.horizontal, DS.Spacing.lg).background(DS.Colors.settingsCardBg)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
    }
}

// MARK: - Shared pieces

/// Label then value on one line; from accessibility sizes the value drops
/// under the label instead of breaking words beside it (P20).
struct SettingsValueStyle: LabeledContentStyle {
    /// Nil inside a Form, whose rows are already at least 44 pt.
    let minHeight: CGFloat?

    func makeBody(configuration: Configuration) -> some View {
        SettingsValueRow(configuration: configuration, minHeight: minHeight)
    }
}

private struct SettingsValueRow: View {
    let configuration: LabeledContentStyleConfiguration
    let minHeight: CGFloat?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                configuration.label
                configuration.content
            }
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
        } else {
            HStack(spacing: DS.Spacing.sm) {
                configuration.label
                Spacer(minLength: DS.Spacing.sm)
                configuration.content
            }
            .frame(minHeight: minHeight)
        }
    }
}

/// A group's color as a small dot beside its name. Decorative.
struct GroupDot: View {
    let colorHex: String

    var body: some View {
        Circle()
            .fill(Color(hex: colorHex))
            .frame(width: 8, height: 8)
            .accessibilityHidden(true)
    }
}
