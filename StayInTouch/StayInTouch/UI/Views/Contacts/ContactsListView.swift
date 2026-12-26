//
//  ContactsListView.swift
//  KeepInTouch
//
//  The Contacts tab (P30, #458): everyone tracked, paused included (I12),
//  as Home's register on paper (P10) in A-Z sections with "#" for the rest
//  (I18), with the system section index. With no one tracked, Home's empty
//  block with "Add from Contacts" replaces the list and search (I15, I51).
//

import SwiftUI

struct ContactsListView: View {
    @ObservedObject var viewModel: HomeViewModel
    @ObservedObject var selectionCoordinator: SelectionCoordinator
    @EnvironmentObject private var purchaseManager: PurchaseManager
    var recentGroups: [RecentGroup]
    var selectPerson: (Person) -> Void

    // Derived list state (filteredPeople, sections, sectionLetters) lives on
    // the view model so it only recomputes when its inputs (allPeople,
    // searchText) actually change — not on every body render (audit E2, #317).
    @StateObject private var listViewModel = ContactsListViewModel()
    @StateObject private var settingsViewModel = SettingsViewModel()
    @State private var isFindingContacts = false
    @State private var showNewContactsPicker = false
    @State private var showLimitedAccessAlert = false
    @State private var showContactsSettingsAlert = false

    /// The page margin (DESIGN.md Layout), shared with Home.
    private static let edge: CGFloat = DS.Spacing.xxl

    // MARK: - Body

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DS.Colors.paper)
                .navigationTitle("Contacts")
                .navigationBarTitleDisplayMode(.large)
                .toolbar {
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
                }
        }
        .onAppear {
            // Subscribing here (rather than in `init`) lets the view model
            // bind to the injected `HomeViewModel` once the view is mounted.
            // Safe to call repeatedly - `bind` replaces its prior cancellables.
            listViewModel.bind(to: viewModel)
        }
        .onReceive(NotificationCenter.default.publisher(for: .personDidChange)) { _ in
            viewModel.load()
        }
        .onReceive(NotificationCenter.default.publisher(for: .contactsDidSync)) { _ in
            viewModel.load()
        }
        .sheet(isPresented: $showNewContactsPicker) {
            // The same picker and cap gate as every other add path (I51).
            NewContactsPickerView(
                contacts: settingsViewModel.pendingNewContacts,
                currentTrackedCount: { settingsViewModel.liveTrackedCount() },
                capSource: "contacts",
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
    }

    /// Search is attached only to the list, so it hides while no one is
    /// tracked (P30).
    @ViewBuilder
    private var content: some View {
        if viewModel.allPeople.isEmpty {
            emptyBlock
        } else {
            contactsList
                .searchable(text: searchText, prompt: "Search")
                .overlay {
                    // "No results" only makes sense when actively searching.
                    // Otherwise an empty `filteredPeople` is just the
                    // one-frame gap before `.onAppear` wires the binding.
                    if listViewModel.filteredPeople.isEmpty && isSearching {
                        ContentUnavailableView.search
                    }
                }
        }
    }

    private var isSearching: Bool {
        !listViewModel.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var searchText: Binding<String> {
        Binding(
            get: { listViewModel.searchText },
            set: { listViewModel.updateSearchText($0) }
        )
    }

    // MARK: - Empty state (P30, Home's P11 block)

    private var emptyBlock: some View {
        RegisterEmptyBlock {
            RegisterEmptyText(headline: "No people yet", line: "Add the people you want to keep in touch with.")
            RegisterEmptyAction(isBusy: isFindingContacts) {
                addContactsFromEmptyState()
            } label: {
                Text("Add from Contacts")
            }
        }
    }

    // MARK: - Contacts List

    private var contactsList: some View {
        let calculator = FrequencyCalculator()
        // Dict lookups: O(1) per row instead of the previous O(M) linear
        // scan through `viewModel.cadences`/`groups` per row (audit E3, #317).
        let cadencesById = viewModel.cadencesById
        let groupsById = viewModel.groupsById
        let isSelecting = selectionCoordinator.isSelectMode
        let sections = listViewModel.sections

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

            // Real sections so the system index can jump to each one; the
            // letter is a section-label row, as on Home (no pinned header).
            ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                Section {
                    sectionLabel(section.letter, top: index == 0 ? DS.Spacing.sm : DS.Spacing.xxl)
                    ForEach(section.people) { person in
                        row(for: person, isSelecting: isSelecting, calculator: calculator, cadencesById: cadencesById, groupsById: groupsById)
                            .listRowInsets(EdgeInsets(top: 0, leading: Self.edge, bottom: 0, trailing: Self.edge))
                            .listRowBackground(DS.Colors.paper)
                    }
                }
                .sectionIndexLabel(section.letter)
            }
        }
        // The register (P10): a plain list on paper, no cards.
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(DS.Colors.paper)
        .environment(\.defaultMinListRowHeight, 0)
        .listSectionIndexVisibility(SectionIndex.visibility(sectionCount: sections.count, suppressed: isSelecting))
    }

    /// The letter in the section-label style (DESIGN.md Register): 24 pt
    /// above between sections, 4 pt below.
    private func sectionLabel(_ letter: String, top: CGFloat) -> some View {
        Text(letter)
            .font(DS.Typography.sectionLabel)
            .foregroundStyle(DS.Colors.secondaryText)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .listRowInsets(EdgeInsets(top: top, leading: Self.edge, bottom: DS.Spacing.xs, trailing: Self.edge))
            .listRowBackground(DS.Colors.paper)
            .listRowSeparator(.hidden)
    }

    // MARK: - Rows

    private func row(
        for person: Person,
        isSelecting: Bool,
        calculator: FrequencyCalculator,
        cadencesById: [UUID: Cadence],
        groupsById: [UUID: Group]
    ) -> some View {
        Button {
            if isSelecting {
                selectionCoordinator.toggle(person.id)
            } else {
                selectPerson(person)
            }
        } label: {
            // Contacts search matches name and nickname only (I18), so the
            // groups line stays off.
            RegisterRow(
                person: person,
                rowStatus: ContactRowStatus(person: person, calculator: calculator, cadencesById: cadencesById),
                groups: person.groupIds.compactMap { groupsById[$0] },
                showsGroups: false,
                isSelected: isSelecting ? selectionCoordinator.contains(person.id) : nil
            )
        }
        .buttonStyle(.plain)
        .selectModeAccessibility(isSelecting: isSelecting, isSelected: selectionCoordinator.contains(person.id))
        // Long press enters select mode with this person picked; the
        // "Select" action gives VoiceOver the same path.
        // High priority, so the lift does not also tap the row and take the
        // person out again (#586). That also blocks the tap of a slow press
        // while selecting, so the press toggles the row itself.
        .highPriorityGesture(
            LongPressGesture(minimumDuration: 0.4).onEnded { _ in
                if selectionCoordinator.isSelectMode {
                    selectionCoordinator.toggle(person.id)
                } else {
                    enterSelectMode(preselecting: person)
                }
            }
        )
        .accessibilityActions {
            if !isSelecting {
                Button("Select") {
                    enterSelectMode(preselecting: person)
                }
            }
        }
    }

    // MARK: - Actions

    private func toggleSelectMode() {
        if selectionCoordinator.isSelectMode {
            selectionCoordinator.exit()
        } else {
            selectionCoordinator.enter(origin: .people)
            AnalyticsService.track("bulk_log.opened", parameters: ["origin": "people"])
        }
    }

    private func enterSelectMode(preselecting person: Person) {
        guard !selectionCoordinator.isSelectMode else { return }
        selectionCoordinator.enter(origin: .people, preselect: person.id)
    }

    /// Same flow as Home's empty state (I15): find contacts not yet tracked,
    /// then the picker, an access alert, or the "no new contacts" toast.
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
