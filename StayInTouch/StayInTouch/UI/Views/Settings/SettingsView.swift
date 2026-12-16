//
//  SettingsView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

struct SettingsView: View {
    @StateObject private var viewModel = SettingsViewModel()
    @EnvironmentObject private var purchaseManager: PurchaseManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var paywallTrigger: PaywallTrigger?
    @State private var showNoNewContactsAlert = false
    @State private var showLimitedAccessAlert = false
    @State private var showContactsSettingsAlert = false
    @State private var contactImportStep: ContactImportStep?
    @State private var pendingImportStep: ContactImportStep?
    @State private var showImportSuccessBanner = false
    @State private var importSuccessCount = 0
    @State private var importBannerTask: Task<Void, Never>?
    @State private var showResetFrequenciesConfirmation = false
    @State private var showResetTipsConfirm = false

    var body: some View {
        List {
            ForEach(SettingsSection.allCases, id: \.self) { section in
                sectionView(section)
            }
        }
        .overlay(alignment: .top) {
            if showImportSuccessBanner {
                importSuccessBanner
                    .transition(MotionPolicy.transition(edge: .top, reduceMotion: reduceMotion))
            }
        }
        .motion(Motion.standard, value: showImportSuccessBanner, fadeWhenReduced: true)
        .listStyle(.insetGrouped)
        .navigationTitle("Settings")
        .contactAccessAlerts(
            showNoNewContacts: $showNoNewContactsAlert,
            showLimitedAccess: $showLimitedAccessAlert,
            showContactsSettings: $showContactsSettingsAlert
        )
        .alert("Reset feature tips?", isPresented: $showResetTipsConfirm) {
            Button("Reset", role: .destructive) { viewModel.resetFeatureTips() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Feature tips will reset the next time you open Keep In Touch.")
        }
        .sheet(item: $contactImportStep, onDismiss: {
            if let next = pendingImportStep {
                pendingImportStep = nil
                contactImportStep = next
            } else if importSuccessCount > 0 {
                showImportSuccessBanner = true
                importBannerTask?.cancel()
                importBannerTask = Task {
                    try? await Task.sleep(for: .seconds(DS.Timing.undoBannerSeconds))
                    guard !Task.isCancelled else { return }
                    showImportSuccessBanner = false
                    importSuccessCount = 0
                }
            }
        }) { step in
            switch step {
            case .pickingContacts:
                NewContactsPickerView(
                    contacts: viewModel.pendingNewContacts,
                    currentTrackedCount: { viewModel.liveTrackedCount() },
                    capSource: "settings",
                    onImport: { selected in
                        pendingImportStep = .assigningGroups(selected: selected)
                        contactImportStep = nil
                    },
                    onCancel: {
                        viewModel.pendingNewContacts = []
                        pendingImportStep = nil
                        contactImportStep = nil
                    }
                )
                .environmentObject(purchaseManager)
            case .assigningGroups(let selected):
                SettingsCadenceAssignmentView(
                    contacts: selected,
                    cadences: viewModel.allCadences,
                    onImport: { assignments in
                        pendingImportStep = .seedingLastTouch(selected: selected, assignments: assignments)
                        contactImportStep = nil
                    },
                    onCancel: {
                        pendingImportStep = nil
                        contactImportStep = nil
                    }
                )
            case .seedingLastTouch(let selected, let assignments):
                SettingsLastTouchSeedingView(
                    contacts: selected,
                    onContinue: { lastTouchSelections in
                        importSuccessCount = selected.count
                        Task {
                            await viewModel.importSelectedContacts(
                                selected,
                                groupAssignments: assignments,
                                lastTouchSelections: lastTouchSelections
                            )
                        }
                        contactImportStep = nil
                    },
                    onCancel: {
                        pendingImportStep = nil
                        contactImportStep = nil
                    }
                )
            }
        }
        .sheet(item: $paywallTrigger) { trigger in
            PaywallView(source: trigger.source)
                .environmentObject(purchaseManager)
        }
        .onAppear { viewModel.load() }
        .onReceive(NotificationCenter.default.publisher(for: .personDidChange)) { _ in
            viewModel.load()
        }
    }

    @ViewBuilder
    private func sectionView(_ section: SettingsSection) -> some View {
        switch section {
        case .people: peopleSection
        case .general: generalSection
        case .help: helpSection
        case .pro: proSection
        case .about: aboutSection
        }
    }

    // MARK: - Rows

    /// Every row label: monochrome symbol and text in the primary text color,
    /// so Buttons and Links don't pick up the green tint.
    private func rowLabel(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .foregroundStyle(DS.Colors.primaryText)
    }

    /// A row with a trailing secondary value (a count, "Pro", a price).
    private func valueRow(_ title: String, systemImage: String, value: String?) -> some View {
        LabeledContent {
            if let value {
                Text(value)
                    .foregroundStyle(DS.Colors.secondaryText)
            }
        } label: {
            rowLabel(title, systemImage: systemImage)
        }
    }

    /// A Pro feature for free users: looks like a normal row with a trailing
    /// "Pro" and opens the paywall.
    private func lockedRow(_ title: String, systemImage: String, source: String) -> some View {
        Button {
            openPaywall(source: source, track: true)
        } label: {
            valueRow(title, systemImage: systemImage, value: SettingsProRow.lockedBadge)
        }
        .accessibilityHint("Opens Keep In Touch Pro")
    }

    private func openPaywall(source: String, track: Bool) {
        if track {
            AnalyticsService.track("pro.gate_tapped", parameters: ["source": source])
        }
        paywallTrigger = PaywallTrigger(source: source)
    }

    // MARK: - People

    private var peopleSection: some View {
        Section("People") {
            NavigationLink {
                ManageCadencesView()
            } label: {
                valueRow("Frequencies", systemImage: SettingsSymbol.frequencies, value: "\(viewModel.cadencesCount)")
            }

            NavigationLink {
                ManageGroupsView()
            } label: {
                valueRow("Groups", systemImage: SettingsSymbol.groups, value: "\(viewModel.groupsCount)")
            }

            if purchaseManager.isPro {
                NavigationLink {
                    PausedContactsView()
                } label: {
                    valueRow("Paused", systemImage: SettingsSymbol.paused, value: "\(viewModel.pausedCount)")
                }
                NavigationLink {
                    SnoozedContactsView()
                } label: {
                    valueRow("Snoozed", systemImage: SettingsSymbol.snoozed, value: "\(viewModel.snoozedCount)")
                }
            } else {
                lockedRow("Paused", systemImage: SettingsSymbol.paused, source: "paused_contacts")
                lockedRow("Snoozed", systemImage: SettingsSymbol.snoozed, source: "snoozed_contacts")
            }

            Button(action: addFromContacts) {
                rowLabel("Add from Contacts", systemImage: SettingsSymbol.addFromContacts)
            }

            if let lastSync = viewModel.settings.lastContactsSyncAt {
                Text("Last synced \(lastSync.shortDisplay()), \(lastSync.formatted(date: .omitted, time: .shortened))")
                    .font(DS.Typography.metadata)
                    .foregroundStyle(DS.Colors.secondaryText)
            }

            if viewModel.isSyncing {
                HStack(spacing: DS.Spacing.md) {
                    ProgressView()
                    Text("Checking contacts...")
                        .font(DS.Typography.metadata)
                        .foregroundStyle(DS.Colors.secondaryText)
                }
            }

            Button {
                showResetFrequenciesConfirmation = true
            } label: {
                rowLabel("Reset last contact dates...", systemImage: SettingsSymbol.resetLastContact)
            }
            .confirmationDialog(
                "Reset last contact dates?",
                isPresented: $showResetFrequenciesConfirmation,
                titleVisibility: .visible
            ) {
                Button("Reset", role: .destructive) {
                    Task { await viewModel.resetAllFrequencies() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Everyone starts fresh from today, and your history, groups and frequencies are kept.")
            }
        }
    }

    private func addFromContacts() {
        Task {
            let count = await viewModel.findNewContacts()
            if count > 0 {
                contactImportStep = .pickingContacts
            } else if viewModel.contactAccessDenied {
                showContactsSettingsAlert = true
            } else if viewModel.contactAccessLimited {
                showLimitedAccessAlert = true
            } else {
                showNoNewContactsAlert = true
            }
        }
    }

    // MARK: - General

    /// Notifications, Appearance, Stats and Data & Privacy share one
    /// headerless group instead of one-row sections that repeat their header.
    private var generalSection: some View {
        Section {
            NavigationLink {
                NotificationSettingsView(viewModel: viewModel)
            } label: {
                rowLabel("Notifications", systemImage: SettingsSymbol.notifications)
            }

            Picker(selection: Binding(
                get: { viewModel.settings.theme },
                set: { newTheme in viewModel.setTheme(newTheme) }
            )) {
                ForEach(Theme.allCases, id: \.self) { theme in
                    Text(theme.displayName).tag(theme)
                }
            } label: {
                rowLabel("Appearance", systemImage: SettingsSymbol.appearance)
            }
            .pickerStyle(.menu)

            if purchaseManager.isPro {
                NavigationLink {
                    StatsView(viewModel: StatsViewModel())
                } label: {
                    rowLabel("Stats & insights", systemImage: SettingsSymbol.stats)
                }
            } else {
                lockedRow("Stats & insights", systemImage: SettingsSymbol.stats, source: "stats")
            }

            NavigationLink {
                DataSettingsView(viewModel: viewModel)
            } label: {
                rowLabel("Data & Privacy", systemImage: SettingsSymbol.dataAndPrivacy)
            }
        }
    }

    // MARK: - Help

    private var helpSection: some View {
        Section("Help") {
            ForEach(SettingsHelpRow.current, id: \.self) { row in
                helpRow(row)
            }
        }
    }

    @ViewBuilder
    private func helpRow(_ row: SettingsHelpRow) -> some View {
        switch row {
        case .showMeAround:
            Button(action: viewModel.replayTutorial) {
                rowLabel(row.title, systemImage: row.systemImage)
            }
            .accessibilityHint("Re-runs the welcome walkthrough on Home")
        case .resetTips:
            Button {
                showResetTipsConfirm = true
            } label: {
                rowLabel(row.title, systemImage: row.systemImage)
            }
            .accessibilityHint("Makes all hint popovers eligible again")
        case .sampleData:
            Toggle(isOn: Binding(
                get: { viewModel.settings.demoModeEnabled },
                set: { newValue in viewModel.setDemoModeEnabled(newValue) }
            )) {
                rowLabel(row.title, systemImage: row.systemImage)
            }
        case .sendTestNotification:
            #if DEBUG
            Button {
                Task { await viewModel.sendTestNotification() }
            } label: {
                rowLabel(row.title, systemImage: row.systemImage)
            }
            #else
            EmptyView()
            #endif
        }
    }

    // MARK: - Pro

    /// One quiet row near the bottom. Free users tap through to the paywall,
    /// which also carries Restore.
    private var proSection: some View {
        Section {
            let trailing = SettingsProRow.trailingText(
                isPro: purchaseManager.isPro,
                displayPrice: purchaseManager.proProduct?.displayPrice
            )
            if purchaseManager.isPro {
                valueRow(SettingsProRow.title, systemImage: SettingsSymbol.pro, value: trailing)
            } else {
                Button {
                    openPaywall(source: "settings_upgrade", track: false)
                } label: {
                    valueRow(SettingsProRow.title, systemImage: SettingsSymbol.pro, value: trailing)
                }
                .accessibilityHint("Shows what Pro unlocks")
            }
        }
    }

    // MARK: - About

    private var appVersion: String {
        "v\(GeneratedVersion.marketing) (\(GeneratedVersion.build))"
    }

    private static let privacyPolicyURL = URL(string: "https://slavins-co.github.io/keep-in-touch/privacy-policy")!

    private var supportURL: URL {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = "kit@slavins.co"
        components.queryItems = [URLQueryItem(name: "subject", value: "Keep In Touch \(appVersion)")]
        return components.url ?? URL(string: "mailto:kit@slavins.co")!
    }

    private var aboutSection: some View {
        Section {
            Link(destination: supportURL) {
                rowLabel("Contact support", systemImage: SettingsSymbol.contactSupport)
            }

            Link(destination: Self.privacyPolicyURL) {
                rowLabel("Privacy policy", systemImage: SettingsSymbol.privacyPolicy)
            }
        } header: {
            Text("About")
        } footer: {
            VStack(spacing: DS.Spacing.sm) {
                Text("Keep In Touch \(appVersion)")
                    .font(DS.Typography.caption)
                    .foregroundStyle(DS.Colors.secondaryText)
                Text("Privacy-first personal CRM")
                    .font(DS.Typography.caption)
                    .foregroundStyle(DS.Colors.secondaryText)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Import Success Banner

    private var importSuccessBanner: some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(DS.Colors.onInk)
                .accessibilityHidden(true)
            Text("Imported \(importSuccessCount) contact\(importSuccessCount == 1 ? "" : "s")")
                .font(DS.Typography.metadata)
                .foregroundStyle(DS.Colors.onInk)
            Spacer()
            Button("Dismiss", systemImage: "xmark", action: dismissImportBanner)
                .labelStyle(.iconOnly)
                .foregroundStyle(DS.Colors.onInk)
        }
        .padding(DS.Spacing.md)
        .background(DS.Colors.ink)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.top, DS.Spacing.sm)
    }

    private func dismissImportBanner() {
        importBannerTask?.cancel()
        showImportSuccessBanner = false
        importSuccessCount = 0
    }
}

private enum ContactImportStep: Identifiable {
    case pickingContacts
    case assigningGroups(selected: [ContactSummary])
    case seedingLastTouch(selected: [ContactSummary], assignments: [String: UUID])

    var id: String {
        switch self {
        case .pickingContacts: return "picking"
        case .assigningGroups: return "groups"
        case .seedingLastTouch: return "seeding"
        }
    }
}
