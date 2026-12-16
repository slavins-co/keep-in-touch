//
//  HomeView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//
//  Home shell (#382): native List under a collapsing large title, one
//  summary line, sentence-case sections, a toolbar filter menu, system
//  search, swipe-to-log (#34) and native multi-select for bulk log.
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
    @State private var showNoNewContactsAlert = false
    @State private var showLimitedAccessAlert = false
    @State private var showContactsSettingsAlert = false

    var body: some View {
        NavigationStack {
            list
                .navigationTitle("Keep In Touch")
                .navigationBarTitleDisplayMode(.large)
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
            LogTouchModal { method, notes, date, timeOfDay in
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
            showNoNewContacts: $showNoNewContactsAlert,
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

    // MARK: - List

    private var list: some View {
        let calculator = FrequencyCalculator()
        let cadencesById = viewModel.cadencesById
        let groupsById = viewModel.groupsById
        let isSelecting = selectionCoordinator.isSelectMode

        return List(selection: $selectionCoordinator.selection) {
            if isSelecting && !recentGroups.isEmpty {
                Section {
                    RecentGroupsSection(
                        groups: recentGroups,
                        peopleById: Dictionary(uniqueKeysWithValues: viewModel.allPeople.map { ($0.id, $0) }),
                        onSelect: selectionCoordinator.chooseRecentGroup
                    )
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }

            if let summary = viewModel.summary, !isSelecting {
                Section {
                    summaryView(summary)
                        .listRowBackground(DS.Colors.paper)
                }
            }

            if tipEligible {
                Section {
                    TipView(logCatchUpTip)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }

            if viewModel.showsAllCaughtUpBanner && !isSelecting {
                Section {
                    AllCaughtUpView()
                        .listRowBackground(Color.clear)
                }
            }

            personSection("Reach out", people: viewModel.overduePeople, anchor: TutorialAnchor.sectionOverdue,
                          calculator: calculator, cadencesById: cadencesById, groupsById: groupsById)
            personSection("Coming up", people: viewModel.dueSoonPeople, anchor: TutorialAnchor.sectionDueSoon,
                          calculator: calculator, cadencesById: cadencesById, groupsById: groupsById)

            personSection("Later", people: viewModel.allGoodPeople, anchor: TutorialAnchor.sectionAllGood,
                          calculator: calculator, cadencesById: cadencesById, groupsById: groupsById)
        }
        .listStyle(.insetGrouped)
        // Paper ground (#446). Rows sit on paper too; the register rows
        // themselves (plain list, stamps, days column) come with P10.
        .scrollContentBackground(.hidden)
        .background(DS.Colors.paper)
        .preference(key: TutorialSectionsKey.self, value: tourSections)
        .environment(\.editMode, .constant(isSelecting ? .active : .inactive))
        .sensoryFeedback(.selection, trigger: selectionCoordinator.selection)
        .overlay { emptyState }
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

    private func summaryView(_ summary: HomeViewModel.HomeSummary) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(summary.headline)
                .font(DS.Typography.homeHeadline)
                .foregroundStyle(DS.Colors.primaryText)
                .monospacedDigit()
            if let detail = summary.detail {
                Text(detail)
                    .font(DS.Typography.body)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .monospacedDigit()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func personSection(
        _ title: String,
        people: [Person],
        anchor: String,
        calculator: FrequencyCalculator,
        cadencesById: [UUID: Cadence],
        groupsById: [UUID: Group]
    ) -> some View {
        if !people.isEmpty {
            Section {
                ForEach(people) { person in
                    row(for: person, calculator: calculator, cadencesById: cadencesById, groupsById: groupsById)
                        .listRowBackground(DS.Colors.paper)
                }
            } header: {
                Text(title)
                    .font(DS.Typography.sectionLabel)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .textCase(nil)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .tutorialAnchor(anchor)
            }
        }
    }

    private func row(
        for person: Person,
        calculator: FrequencyCalculator,
        cadencesById: [UUID: Cadence],
        groupsById: [UUID: Group]
    ) -> some View {
        let card = ContactCard(
            person: person,
            rowStatus: ContactRowStatus(person: person, calculator: calculator, cadencesById: cadencesById),
            groups: person.groupIds.compactMap { groupsById[$0] }
        )

        // In select mode the List owns taps (native checkmarks); outside it
        // a tap opens the person. No `if` inside `.swipeActions` (lesson).
        return SwiftUI.Group {
            if selectionCoordinator.isSelectMode {
                card
            } else {
                Button {
                    selectPerson(person)
                } label: {
                    card
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens contact details")
            }
        }
        .tag(person.id)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button("Log", systemImage: "checkmark.circle") {
                personToLog = person
            }
            .tint(DS.Colors.accent)
        }
        // Single-person actions are off during multi-select, so a catch-up
        // being batch-logged can't also be logged on its own.
        .contextMenu {
            if !selectionCoordinator.isSelectMode {
                Button("Log", systemImage: "checkmark.circle") {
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

    // MARK: - Empty states

    @ViewBuilder
    private var emptyState: some View {
        if !hasAnyPeople {
            if isSearching {
                ContentUnavailableView.search
            } else if viewModel.isFilterActive {
                ContentUnavailableView {
                    Label("No matches", systemImage: "line.3.horizontal.decrease.circle")
                } description: {
                    Text("No one matches these filters.")
                } actions: {
                    Button("Clear filters") { clearFilters() }
                }
            } else if viewModel.isEveryonePaused {
                // Words only; the styling comes with P11.
                ContentUnavailableView {
                    Label("Everyone is paused.", systemImage: "pause.circle")
                } description: {
                    Text("Paused people are on the Contacts tab.")
                }
            } else {
                ContentUnavailableView {
                    Label("No people yet", systemImage: Symbols.people)
                } description: {
                    Text("Add the people you want to keep in touch with.")
                } actions: {
                    Button {
                        addContactsFromEmptyState()
                    } label: {
                        if isFindingContacts {
                            ProgressView()
                        } else {
                            Text("Add from Contacts")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .onInkProminentLabel()
                    .disabled(isFindingContacts)
                }
            }
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(selectionCoordinator.isSelectMode ? "Done" : "Select") {
                toggleSelectMode()
            }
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
            Label(
                "Filter",
                systemImage: viewModel.isFilterActive
                    ? "line.3.horizontal.decrease.circle.fill"
                    : "line.3.horizontal.decrease.circle"
            )
        }
        .accessibilityValue(viewModel.isFilterActive ? "On" : "Off")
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
        SuccessToastManager.shared.show("Logged a connection with \(person.displayName)")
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
                showNoNewContactsAlert = true
            }
        }
    }
}
