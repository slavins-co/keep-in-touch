//
//  HomeView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//
//  Home shell (#382): a plain register list on paper (P10, #455) led by the
//  headline block or the filter line (P9, #456), sentence-case section
//  labels, a toolbar filter menu, system search, swipe-to-log (#34) and
//  select mode for bulk log (P12, #457: the row's own check, no row fill). With no one to list, a leading empty
//  block replaces the list (P11, #456).
//

import SwiftUI
import TipKit

struct HomeView: View {
    @ObservedObject var viewModel: HomeViewModel
    @ObservedObject var selectionCoordinator: SelectionCoordinator
    @EnvironmentObject private var purchaseManager: PurchaseManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var recentGroups: [RecentGroup]
    var selectPerson: (Person) -> Void
    @StateObject private var settingsViewModel = SettingsViewModel()
    @State private var logCatchUpTip = LogCatchUpTip()
    @State private var personToLog: Person?
    @State private var isFindingContacts = false
    @State private var showNewContactsPicker = false
    @State private var showLimitedAccessAlert = false
    @State private var showContactsSettingsAlert = false

    var body: some View {
        NavigationStack {
            content
                // The title is for VoiceOver and the app switcher; the
                // headline is the visible heading (P9).
                .navigationTitle("Home")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(removing: .title)
                .searchable(text: searchText, prompt: "Search")
                .toolbar { toolbarContent }
        }
        .onChange(of: viewModel.selectedCadenceId) { _, newValue in
            if newValue != nil {
                AnalyticsService.track("filter.applied", parameters: ["type": "cadence"])
            }
            MotionPolicy.withMotion(Motion.quick, reduceMotion: reduceMotion) { viewModel.applyFilters() }
        }
        .onChange(of: viewModel.selectedGroupId) { _, newValue in
            if newValue != nil {
                AnalyticsService.track("filter.applied", parameters: ["type": "group"])
            }
            MotionPolicy.withMotion(Motion.quick, reduceMotion: reduceMotion) { viewModel.applyFilters() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .personDidChange)) { _ in
            viewModel.load()
        }
        .onReceive(NotificationCenter.default.publisher(for: .contactsDidSync)) { _ in
            viewModel.load()
        }
        .sheet(item: $personToLog) { person in
            LogTouchModal(person: person) { method, notes, date, timeOfDay in
                logTouch(for: person, method: method, notes: notes, date: date, timeOfDay: timeOfDay)
            }
        }
        .sheet(isPresented: $showNewContactsPicker) {
            NewContactsPickerView(
                contacts: settingsViewModel.pendingNewContacts,
                currentTrackedCount: { settingsViewModel.liveTrackedCount() },
                capSource: "home",
                onImport: { selected in
                    Task {
                        await settingsViewModel.importSelectedContacts(selected)
                    }
                    showNewContactsPicker = false
                },
                onCancel: {
                    settingsViewModel.pendingNewContacts = []
                    showNewContactsPicker = false
                }
            )
            .environmentObject(purchaseManager)
        }
        .contactAccessAlerts(
            showLimitedAccess: $showLimitedAccessAlert,
            showContactsSettings: $showContactsSettingsAlert
        )
        .onAppear {
            // `HomeViewModel.init` already triggers `load()`. Calling it again
            // here would double-fetch on first cold render. Notification-driven
            // reloads (`.personDidChange`, `.contactsDidSync`) still fire.
            viewModel.recordAppOpen()
            Task { await LogCatchUpTip.homeAppeared.donate() }
        }
    }

    /// Home's sections don't collapse, so any listed person is a visible row.
    private var tipEligible: Bool {
        LogCatchUpTip.isTipEligible(
            showsAllCaughtUpBanner: viewModel.showsAllCaughtUpBanner,
            isSelectMode: selectionCoordinator.isSelectMode,
            hasVisibleRow: hasAnyPeople
        )
    }

    private var hasAnyPeople: Bool {
        !(viewModel.overduePeople.isEmpty && viewModel.dueSoonPeople.isEmpty && viewModel.allGoodPeople.isEmpty)
    }

    private var isSearching: Bool {
        !viewModel.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Clamps to 100 characters and routes writes through the view model so
    /// the debounced filter and search analytics run (same as pre-#382).
    private var searchText: Binding<String> {
        Binding(
            get: { viewModel.searchText },
            set: { viewModel.updateSearchText(String($0.prefix(100))) }
        )
    }

    // MARK: - Layout

    /// Home's page margin (DESIGN.md Layout): every block aligns to it.
    private static let edge: CGFloat = DS.Spacing.xxl

    /// The empty block replaces the list when no one is listed for a reason
    /// other than search (search keeps the system's empty view).
    private var emptyKind: EmptyKind? {
        guard !hasAnyPeople, !isSearching else { return nil }
        if viewModel.isFilterActive { return .noMatches }
        if viewModel.isEveryonePaused { return .everyonePaused }
        return .noPeople
    }

    private var content: some View {
        SwiftUI.Group {
            if let emptyKind {
                emptyBlock(emptyKind)
            } else {
                list
            }
        }
        .preference(key: TutorialSectionsKey.self, value: tourSections)
    }

    // MARK: - List

    private var list: some View {
        let calculator = FrequencyCalculator()
        let cadencesById = viewModel.cadencesById
        let groupsById = viewModel.groupsById
        let isSelecting = selectionCoordinator.isSelectMode

        return List {
            if isSelecting && !recentGroups.isEmpty {
                RecentGroupsSection(
                    groups: recentGroups,
                    peopleById: Dictionary(uniqueKeysWithValues: viewModel.allPeople.map { ($0.id, $0) }),
                    onSelect: selectionCoordinator.chooseRecentGroup
                )
                .listRowInsets(EdgeInsets())
                .listRowBackground(DS.Colors.paper)
                .listRowSeparator(.hidden)
            }

            if !isSelecting {
                topBlock
            }

            if tipEligible {
                TipView(logCatchUpTip)
                    .listRowInsets(EdgeInsets(top: 0, leading: Self.edge, bottom: DS.Spacing.xxl, trailing: Self.edge))
                    .listRowBackground(DS.Colors.paper)
                    .listRowSeparator(.hidden)
                }

            let sections = visibleSections
            ForEach(Array(sections.enumerated()), id: \.element.anchor) { index, section in
                sectionLabel(section.title, anchor: section.anchor, top: labelTop(index: index, isSelecting: isSelecting))
                ForEach(section.people) { person in
                    row(for: person, calculator: calculator, cadencesById: cadencesById, groupsById: groupsById)
                        .listRowInsets(EdgeInsets(top: 0, leading: Self.edge, bottom: 0, trailing: Self.edge))
                        .listRowBackground(DS.Colors.paper)
                }
            }
        }
        // The register (P10): a plain list on paper, no cards. Section labels
        // are rows, so the gaps around them are exact.
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(DS.Colors.paper)
        .environment(\.defaultMinListRowHeight, 0)
        .sensoryFeedback(.selection, trigger: selectionCoordinator.selection)
        .overlay {
            if !hasAnyPeople && isSearching {
                ContentUnavailableView.search
            }
        }
        .refreshable {
            await viewModel.refreshFromContacts()
        }
    }

    private var tourSections: Set<String> {
        var sections: Set<String> = []
        if !viewModel.overduePeople.isEmpty { sections.insert(TutorialAnchor.sectionOverdue) }
        if !viewModel.dueSoonPeople.isEmpty { sections.insert(TutorialAnchor.sectionDueSoon) }
        if !viewModel.allGoodPeople.isEmpty { sections.insert(TutorialAnchor.sectionAllGood) }
        return sections
    }

    private struct PersonSection {
        let title: String
        let anchor: String
        let people: [Person]
    }

    /// Bucket order is fixed (I26): Reach out, Coming up, Later. Empty
    /// buckets are left out.
    private var visibleSections: [PersonSection] {
        [
            PersonSection(title: "Reach out", anchor: TutorialAnchor.sectionOverdue, people: viewModel.overduePeople),
            PersonSection(title: "Coming up", anchor: TutorialAnchor.sectionDueSoon, people: viewModel.dueSoonPeople),
            PersonSection(title: "Later", anchor: TutorialAnchor.sectionAllGood, people: viewModel.allGoodPeople)
        ].filter { !$0.people.isEmpty }
    }

    /// 24 pt between sections. The first label sits right under the top
    /// block (whose bottom inset is the 24 pt gap), or 8 pt from the top
    /// when nothing leads the list (searching, select mode).
    private func labelTop(index: Int, isSelecting: Bool) -> CGFloat {
        if index > 0 { return DS.Spacing.xxl }
        let somethingLeads = (!isSelecting && topContent != .none)
            || tipEligible
            || (isSelecting && !recentGroups.isEmpty)
        return somethingLeads ? 0 : DS.Spacing.sm
    }

    private func sectionLabel(_ title: String, anchor: String, top: CGFloat) -> some View {
        Text(title)
            .font(DS.Typography.sectionLabel)
            .foregroundStyle(DS.Colors.secondaryText)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .accessibilityAddTraits(.isHeader)
            .tutorialAnchor(anchor)
            .frame(maxWidth: .infinity, alignment: .leading)
            .listRowInsets(EdgeInsets(top: top, leading: Self.edge, bottom: DS.Spacing.xs, trailing: Self.edge))
            .listRowBackground(DS.Colors.paper)
            .listRowSeparator(.hidden)
    }

    // MARK: - Top block (P9)

    private enum TopContent: Equatable {
        case none
        case headline(String, subline: String?)
        case filter(String)
    }

    /// What leads the list: the filter line while a filter is on, else the
    /// headline (or caught up), else nothing (searching).
    private var topContent: TopContent {
        if viewModel.isFilterActive {
            return .filter(viewModel.filterSummary ?? "Filters on")
        }
        if let summary = viewModel.summary {
            return .headline(summary.headline, subline: summary.detail)
        }
        if viewModel.showsAllCaughtUpBanner {
            return .headline(WidgetDataProvider.caughtUpTitle, subline: WidgetDataProvider.caughtUpDetail)
        }
        return .none
    }

    @ViewBuilder
    private var topBlock: some View {
        switch topContent {
        case let .headline(headline, subline):
            HomeHeadlineBlock(headline: headline, subline: subline)
                .listRowInsets(EdgeInsets(top: DS.Spacing.xs, leading: Self.edge, bottom: DS.Spacing.xxl, trailing: Self.edge))
                .listRowBackground(DS.Colors.paper)
                .listRowSeparator(.hidden)
        case let .filter(summary):
            filterLine(summary)
                .listRowInsets(EdgeInsets(top: 0, leading: Self.edge, bottom: DS.Spacing.lg, trailing: Self.edge))
                .listRowBackground(DS.Colors.paper)
                .listRowSeparator(.hidden)
        case .none:
            EmptyView()
        }
    }

    /// "Showing Monthly, Friend" with Clear, which resets both filters (I18).
    private func filterLine(_ summary: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.md) {
            Text(summary)
                .font(DS.Typography.body)
                .foregroundStyle(DS.Colors.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Clear") { clearFilters() }
                .font(DS.Typography.button)
                .foregroundStyle(DS.Colors.ink)
                .buttonStyle(.plain)
                .frame(minWidth: DS.Spacing.tapTarget, minHeight: DS.Spacing.tapTarget)
                .contentShape(Rectangle())
                .fixedSize()
                .accessibilityHint("Shows everyone")
        }
    }

    // MARK: - Rows

    private func row(
        for person: Person,
        calculator: FrequencyCalculator,
        cadencesById: [UUID: Cadence],
        groupsById: [UUID: Group]
    ) -> some View {
        let isSelecting = selectionCoordinator.isSelectMode
        let isSelected = selectionCoordinator.contains(person.id)
        let card = RegisterRow(
            person: person,
            rowStatus: ContactRowStatus(person: person, calculator: calculator, cadencesById: cadencesById),
            groups: person.groupIds.compactMap { groupsById[$0] },
            showsGroups: viewModel.showsRowGroups,
            isSelected: isSelecting ? isSelected : nil
        )

        // In select mode a tap toggles the row's check (P12); outside it a
        // tap opens the person.
        return Button {
            if isSelecting {
                selectionCoordinator.toggle(person.id)
            } else {
                selectPerson(person)
            }
        } label: {
            card
        }
        .buttonStyle(.plain)
        .selectModeAccessibility(isSelecting: isSelecting, isSelected: isSelected)
        .modifier(LogSwipe(isEnabled: !isSelecting) { personToLog = person })
        // Single-person actions are off during multi-select, so a catch-up
        // being batch-logged can't also be logged on its own (I5).
        .contextMenu {
            if !selectionCoordinator.isSelectMode {
                Button("Log", systemImage: Symbols.done) {
                    personToLog = person
                }
                Button("Open", systemImage: "person.crop.circle") {
                    selectPerson(person)
                }
            }
        }
        .accessibilityActions {
            if !selectionCoordinator.isSelectMode {
                Button("Log connection") {
                    personToLog = person
                }
            }
        }
    }

    // MARK: - Empty states (P11)

    private enum EmptyKind {
        case noPeople
        case noMatches
        case everyonePaused
    }

    /// A leading block at the 24 pt edge that scrolls, so its action never
    /// sits under the tab bar at accessibility sizes.
    private func emptyBlock(_ kind: EmptyKind) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                switch kind {
                case .noPeople:
                    emptyText("No people yet", line: "Add the people you want to keep in touch with.")
                    emptyAction(isBusy: isFindingContacts) {
                        addContactsFromEmptyState()
                    } label: {
                        Text("Add from Contacts")
                    }
                case .noMatches:
                    emptyText("No matches", line: "No one matches these filters.")
                    emptyAction(isBusy: false) {
                        clearFilters()
                    } label: {
                        Text("Clear filters")
                    }
                case .everyonePaused:
                    emptyText("Everyone is paused.", line: "Paused people are on the Contacts tab.")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Self.edge)
            .padding(.top, DS.Spacing.sm)
            .padding(.bottom, DS.Spacing.xxxl)
        }
        .background(DS.Colors.paper)
        .refreshable {
            await viewModel.refreshFromContacts()
        }
    }

    @ViewBuilder
    private func emptyText(_ headline: String, line: String) -> some View {
        Text(headline)
            .font(DS.Typography.homeHeadline)
            .foregroundStyle(DS.Colors.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        Text(line)
            .font(DS.Typography.body)
            .foregroundStyle(DS.Colors.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// One full-width ink capsule; the label wraps rather than truncating.
    /// While busy it shows a spinner and stays disabled (I15).
    private func emptyAction<Label: View>(
        isBusy: Bool,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) -> some View {
        Button(action: action) {
            SwiftUI.Group {
                if isBusy {
                    ProgressView()
                        .tint(DS.Colors.onInk)
                } else {
                    label()
                        .font(DS.Typography.button)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(DS.Colors.ink)
        .onInkProminentLabel()
        .disabled(isBusy)
        .padding(.top, DS.Spacing.sm)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(selectionCoordinator.isSelectMode ? "Done" : "Select") {
                toggleSelectMode()
            }
            .fontWeight(selectionCoordinator.isSelectMode ? .semibold : nil)
            .disabled(viewModel.allPeople.isEmpty && !selectionCoordinator.isSelectMode)
            .accessibilityHint(selectionCoordinator.isSelectMode
                               ? "Leaves selection without logging"
                               : "Selects several people to log one connection for all of them")
        }

        ToolbarItem(placement: .topBarTrailing) {
            filterMenu
        }
    }

    private var filterMenu: some View {
        Menu {
            Picker("Frequency", selection: $viewModel.selectedCadenceId) {
                Text("All frequencies").tag(UUID?.none)
                ForEach(viewModel.cadences) { cadence in
                    Text(cadence.name).tag(Optional(cadence.id))
                }
            }
            .pickerStyle(.menu)

            if !viewModel.groups.isEmpty {
                Picker("Group", selection: $viewModel.selectedGroupId) {
                    Text("All groups").tag(UUID?.none)
                    ForEach(viewModel.groups) { group in
                        Text(group.name).tag(Optional(group.id))
                    }
                }
                .pickerStyle(.menu)
            }

            if viewModel.isFilterActive {
                Button("Clear filters", systemImage: "xmark.circle") { clearFilters() }
            }
        } label: {
            FilterButtonLabel(count: viewModel.activeFilterCount)
        }
        .accessibilityLabel("Filter")
        .accessibilityValue(FilterButtonLabel.accessibilityValue(count: viewModel.activeFilterCount))
    }

    // MARK: - Actions

    private func toggleSelectMode() {
        if selectionCoordinator.isSelectMode {
            selectionCoordinator.exit()
        } else {
            selectionCoordinator.enter(origin: .home)
            AnalyticsService.track("bulk_log.opened", parameters: ["origin": "home"])
        }
    }

    private func clearFilters() {
        MotionPolicy.withMotion(Motion.quick, reduceMotion: reduceMotion) { viewModel.clearFilters() }
    }

    /// Returns false when the save failed: the sheet then stays open with its
    /// own "Couldn't save" alert and the typed notes (#369).
    private func logTouch(for person: Person, method: TouchMethod, notes: String?, date: Date, timeOfDay: TimeOfDay?) -> Bool {
        guard viewModel.logTouch(for: person.id, method: method, notes: notes, date: date, timeOfDay: timeOfDay) else {
            return false
        }
        ToastCenter.shared.show("Logged a connection with \(person.displayName)")
        personToLog = nil
        return true
    }

    private func addContactsFromEmptyState() {
        isFindingContacts = true
        Task {
            let count = await settingsViewModel.findNewContacts()
            isFindingContacts = false
            if count > 0 {
                showNewContactsPicker = true
            } else if settingsViewModel.contactAccessDenied {
                showContactsSettingsAlert = true
            } else if settingsViewModel.contactAccessLimited {
                showLimitedAccessAlert = true
            } else {
                ToastCenter.shared.show(ContactAccessAlerts.noNewContactsMessage)
            }
        }
    }
}

/// The leading full swipe "Log" (I5). Off in select mode, as the system's
/// edit mode turned it off before P12. The condition sits outside
/// `.swipeActions`: an `if` inside its builder kills the gesture on every
/// row (lesson).
private struct LogSwipe: ViewModifier {
    let isEnabled: Bool
    let log: () -> Void

    func body(content: Content) -> some View {
        if isEnabled {
            content.swipeActions(edge: .leading, allowsFullSwipe: true) {
                Button("Log", systemImage: Symbols.done, action: log)
                    .tint(DS.Colors.accent)
            }
        } else {
            content
        }
    }
}
