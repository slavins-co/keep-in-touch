//
//  HomePreviews.swift
//  KeepInTouch
//
//  Design-audit previews for Home and logging (inventory H1-H43).
//  One preview per renderable state, named "Home, H<n> <state>", in
//  inventory order. Skipped ids are listed at the bottom of this file.
//

#if DEBUG
import SwiftUI

// MARK: - Helpers

/// The real HomeView on a host store, with hooks to put the view model and
/// selection coordinator in a state, and the app's toast overlays attached.
@MainActor
private struct HomeStateScreen: View {
    @StateObject private var viewModel: HomeViewModel
    @StateObject private var selection: SelectionCoordinator
    private let showsRecent: Bool

    init(
        context: PreviewContext,
        showsRecent: Bool = false,
        configure: @escaping @MainActor (HomeViewModel, SelectionCoordinator) -> Void = { _, _ in }
    ) {
        self.showsRecent = showsRecent
        let coordinator = SelectionCoordinator()
        _selection = StateObject(wrappedValue: coordinator)
        _viewModel = StateObject(wrappedValue: {
            let model = HomeViewModel(dependencies: context.dependencies)
            configure(model, coordinator)
            return model
        }())
    }

    private var recentGroups: [RecentGroup] {
        guard showsRecent else { return [] }
        let ids = viewModel.allPeople.map(\.id)
        guard ids.count >= 5 else { return [] }
        return [
            RecentGroup(id: UUID(), personIds: Array(ids[0..<3]), createdAt: Date()),
            RecentGroup(id: UUID(), personIds: Array(ids[2..<5]), createdAt: Date()),
        ]
    }

    var body: some View {
        TabView {
            HomeView(viewModel: viewModel, selectionCoordinator: selection, recentGroups: recentGroups, selectPerson: { _ in })
                .toastHost()
                .selectionCommitBar(selection, onCommit: {})
                .tabItem { Label("Home", systemImage: "house") }
            Text("Contacts").tabItem { Label("Contacts", systemImage: "person.2") }
            Text("Settings").tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .tint(DS.Colors.accent)
    }
}

/// Selects the first `count` people and enters select mode.
@MainActor
private func enterSelectMode(_ model: HomeViewModel, _ coordinator: SelectionCoordinator, count: Int) {
    coordinator.enter(origin: .home)
    coordinator.selection = Set(model.allPeople.prefix(count).map(\.id))
}

/// "Forgot someone?": re-enters select mode editing a batch of the first
/// `count` people (I7).
@MainActor
private func enterBatchEdit(_ model: HomeViewModel, _ coordinator: SelectionCoordinator, count: Int) {
    let now = Date()
    let events = model.allPeople.prefix(count).map {
        TouchEvent(id: UUID(), personId: $0.id, at: now, method: .irl, notes: nil, timeOfDay: .evening, createdAt: now, modifiedAt: now)
    }
    if let context = BatchEditContext.make(from: events, method: .irl, notes: nil, date: now, timeOfDay: .evening) {
        coordinator.enterBatchEdit(context)
    }
}

private func spec(_ name: String) -> PreviewSpec {
    (PreviewFixtures.allSpecs.first { $0.name == name }) ?? PreviewFixtures.allSpecs[0]
}

/// A Home screen holding only the given people, so one row state shows alone.
@MainActor
private func singleStateHome(_ specs: [PreviewSpec]) -> some View {
    PreviewHost(specs: specs) { context in
        HomeStateScreen(context: context)
    }
}

private let longNameSpec = PreviewSpec(
    name: PreviewFixtures.longName, nickname: "Max", cadence: "Monthly", daysSince: 41, method: .call,
    groups: ["Work", "Mentor", "Friend", "Family"], avatarHex: "#4ECDC4"
)

/// Kate-sized wrapper for pieces that take bindings.
private struct NotesLimitDemo: View {
    @State private var notes = String(String(repeating: PreviewFixtures.longNote + " ", count: 4).prefix(500))
    @State private var timeOfDay: TimeOfDay? = .evening
    var body: some View {
        Form {
            TouchTimeAndNotesFields(selectedTimeOfDay: $timeOfDay, notes: $notes) { EmptyView() }
        }
    }
}

private struct MethodPickerDemo: View {
    @State private var method: TouchMethod = .facetime
    var body: some View {
        Form { TouchMethodPicker(selection: $method) }
    }
}

// MARK: - Previews (inventory order)

#Preview("Home, H2 empty, no people") {
    singleStateHome([])
}

#Preview("Home, H4 empty, search with no results") {
    PreviewHost { context in
        HomeStateScreen(context: context) { model, _ in
            model.searchText = "zzqx"
            model.applyFilters()
        }
    }
}

#Preview("Home, H5 empty, filter with no results") {
    PreviewHost { context in
        HomeStateScreen(context: context) { model, _ in
            let used = Set(model.allPeople.flatMap(\.groupIds))
            model.selectedGroupId = model.groups.first { !used.contains($0.id) }?.id
            model.applyFilters()
        }
    }
}

// Also covers H7 (summary line; the typical list shows a headline with detail).
#Preview("Home, H6 typical") {
    PreviewHost { context in
        HomeStateScreen(context: context)
    }
}

#Preview("Home, H8 all caught up") {
    singleStateHome([
        PreviewSpec(name: "Fixture Snoozed A", cadence: "Weekly", daysSince: 20, method: .call, snoozedForDays: 5, avatarHex: "#FFC6FF"),
        PreviewSpec(name: "Fixture Snoozed B", cadence: "Monthly", daysSince: 50, method: .text, snoozedForDays: 9, avatarHex: "#A0C4FF"),
        PreviewSpec(name: "Fixture Snoozed C", cadence: "Quarterly", daysSince: 100, method: .email, snoozedForDays: 14, avatarHex: "#CAFFBF"),
    ])
}

#Preview("Home, H9 none ever logged, no banner") {
    singleStateHome([
        PreviewSpec(name: "Fixture Never A", cadence: "Monthly", daysSince: nil, avatarHex: "#BDB2FF"),
        PreviewSpec(name: "Fixture Never B", cadence: "Weekly", daysSince: nil, avatarHex: "#A0C4FF"),
        PreviewSpec(name: "Fixture Never C", cadence: "Quarterly", daysSince: nil, avatarHex: "#CAFFBF"),
    ])
}

// The filter line reads "Showing Monthly, Friend", and the group filter
// turns on each row's groups line (Q2).
#Preview("Home, H11 filter active (frequency and group)") {
    PreviewHost { context in
        HomeStateScreen(context: context) { model, _ in
            model.selectedCadenceId = model.cadences.first { $0.name == "Monthly" }?.id
            model.selectedGroupId = model.groups.first { $0.name == "Friend" }?.id
            model.applyFilters()
        }
    }
}

#Preview("Home, H11b filter active, frequency only") {
    PreviewHost { context in
        HomeStateScreen(context: context) { model, _ in
            model.selectedCadenceId = model.cadences.first { $0.name == "Monthly" }?.id
            model.applyFilters()
        }
    }
}

// A search by group name: the groups line shows why each row matched (Q2).
#Preview("Home, H4b search by group name") {
    PreviewHost(specs: PreviewFixtures.allSpecs + [longNameSpec]) { context in
        HomeStateScreen(context: context) { model, _ in
            model.searchText = "Work"
            model.applyFilters()
        }
    }
}

#Preview("Home, H6 typical, AX5") {
    PreviewHost { context in
        HomeStateScreen(context: context)
    }
    .dynamicTypeSize(.accessibility5)
}

#Preview("Home, H6 typical, long name") {
    PreviewHost(specs: PreviewFixtures.allSpecs + [longNameSpec]) { context in
        HomeStateScreen(context: context)
    }
}

#Preview("Home, H2 empty, no people, AX5") {
    singleStateHome([])
        .dynamicTypeSize(.accessibility5)
}

#Preview("Home, H2b empty, everyone paused") {
    singleStateHome([spec("David Taylor"), PreviewSpec(name: "Fixture Paused B", cadence: "Monthly", daysSince: 30, paused: true)])
}

#Preview("Home, H13 select mode, recent groups, selection") {
    PreviewHost { context in
        HomeStateScreen(context: context, showsRecent: true) { model, coordinator in
            enterSelectMode(model, coordinator, count: 3)
        }
    }
}

#Preview("Home, H14 select mode, zero selected") {
    PreviewHost { context in
        HomeStateScreen(context: context) { model, coordinator in
            enterSelectMode(model, coordinator, count: 0)
        }
    }
}

#Preview("Home, H13 select mode, recent groups, selection, AX5") {
    PreviewHost { context in
        HomeStateScreen(context: context, showsRecent: true) { model, coordinator in
            enterSelectMode(model, coordinator, count: 3)
        }
    }
    .dynamicTypeSize(.accessibility5)
}

#Preview("Home, P12 select mode, batch edit (Forgot someone?)") {
    PreviewHost { context in
        HomeStateScreen(context: context, showsRecent: true) { model, coordinator in
            enterBatchEdit(model, coordinator, count: 2)
        }
    }
}

#Preview("Home, H15 row overdue") {
    singleStateHome([spec("Mom")])
}

#Preview("Home, H16 row due soon") {
    singleStateHome([spec("Daniel Higgins Jr.")])
}

#Preview("Home, H17 row due today and on track") {
    singleStateHome([spec("Fixture Due Today"), spec("Hank M. Zakroff")])
}

#Preview("Home, H18 row paused") {
    singleStateHome([spec("David Taylor")])
}

#Preview("Home, H19 row snoozed") {
    singleStateHome([spec("Fixture Snoozed")])
}

#Preview("Home, H20 row birthday today") {
    singleStateHome([spec("Anna Haro")])
}

#Preview("Home, H21 row never logged") {
    singleStateHome([spec("Fixture Never Logged")])
}

#Preview("Home, H22 row long name, nickname, four groups") {
    singleStateHome([longNameSpec, spec("Kate Bell")])
}

#Preview("Home, H22b row long name, nickname, setting off") {
    singleStateHome([longNameSpec, spec("Kate Bell")])
        .environment(\.showsNicknames, false)
}

#Preview("Home, H23 row Dynamic Type xLarge, long name") {
    singleStateHome([longNameSpec, spec("Mom")])
        .dynamicTypeSize(.xLarge)
}

#Preview("Home, H24 row Dynamic Type accessibility1, long name") {
    singleStateHome([longNameSpec, spec("Mom")])
        .dynamicTypeSize(.accessibility1)
}

#Preview("Home, H25 select mode, rows on and off") {
    PreviewHost { context in
        HomeStateScreen(context: context) { model, coordinator in
            enterSelectMode(model, coordinator, count: 2)
        }
    }
}

// H26 (swipe Log, context menu) is interaction only: see findings.

#Preview("Home, H27 log sheet, typical form") {
    PreviewHost { _ in
        LogTouchModal(person: PreviewStore.kateDetail().0) { _, _, _, _ in true }
    }
}

#Preview("Home, H29 method picker, secondary selected") {
    MethodPickerDemo()
}

#Preview("Home, H30 notes at character limit") {
    NotesLimitDemo()
}

#Preview("Home, H31 bulk log, new batch") {
    PreviewHost(pro: true) { context in
        BulkLogTouchModal(
            people: Array(context.dependencies.personRepository.fetchTracked(includePaused: true).prefix(4)),
            onSave: { _, _, _, _, _ in true },
            onRemove: { _ in }
        )
    }
}

#Preview("Home, H32 bulk log, batch edit prefilled") {
    PreviewHost(pro: true) { context in
        BulkLogTouchModal(
            people: Array(context.dependencies.personRepository.fetchTracked(includePaused: true).prefix(3)),
            initialMethod: .call,
            initialNotes: "Lodge dinner, everyone showed up",
            initialTimeOfDay: .evening,
            isBatchEdit: true,
            onSave: { _, _, _, _, _ in true },
            onRemove: { _ in }
        )
    }
}

// Covers H34's action variant. Message-only and skipped-count variants share the layout.
#Preview("Home, H34 success toast with action") {
    PreviewHost { context in
        HomeStateScreen(context: context)
            .onAppear {
                ToastCenter.shared.show("Logged a connection with 3 people (1 skipped)", actionTitle: "Forgot someone?")
            }
    }
}

#Preview("Home, H36 error toast") {
    PreviewHost { context in
        HomeStateScreen(context: context)
            .onAppear {
                ToastCenter.shared.showError(AppError.saveFailed("preview"))
            }
    }
}

// Shows the "both" variant; inactive and overwhelmed differ only in title and body.
#Preview("Home, H37 fresh start prompt") {
    FreshStartPromptView(reason: .both, onFreshStart: {}, onDismiss: {})
}

#Preview("Home, H37 fresh start prompt, overwhelmed") {
    FreshStartPromptView(reason: .overwhelmed, onFreshStart: {}, onDismiss: {})
}

#Preview("Home, H39 tab bar") {
    PreviewHost { context in
        PreviewHomeScreen(context: context)
    }
}

// Covers H41's Limited Contact Access alert; the other two alerts share the modifier.
#Preview("Home, H41 contact access alert, limited") {
    PreviewHost { context in
        HomeStateScreen(context: context)
            .contactAccessAlerts(
                showLimitedAccess: .constant(true),
                showContactsSettings: .constant(false)
            )
    }
}

#Preview("Home, H42 new contacts picker, free cap") {
    PreviewHost(specs: PreviewFixtures.nearCapSpecs) { context in
        NewContactsPickerView(
            contacts: [
                ContactSummary(identifier: "a", displayName: "Anna Haro", initials: "AH"),
                ContactSummary(identifier: "b", displayName: "Daniel Higgins Jr.", initials: "DH"),
                ContactSummary(identifier: "c", displayName: "David Taylor", initials: "DT"),
                ContactSummary(identifier: "d", displayName: "Hank M. Zakroff", initials: "HZ"),
                ContactSummary(identifier: "e", displayName: PreviewFixtures.longName, nickname: "Max", initials: "ML"),
            ],
            currentTrackedCount: { ProConfig.freeContactLimit - 1 },
            capSource: "home",
            onImport: { _ in },
            onCancel: {}
        )
    }
}

#Preview("Home, H43 paywall from widget link") {
    PreviewHost { _ in
        PaywallView(source: "widget")
    }
}

// MARK: - Bold Text

#Preview("Home, Bold Text, typical") {
    PreviewHost { context in
        HomeStateScreen(context: context)
    }
    .previewBoldText()
}

#Preview("Home, Bold Text, log sheet") {
    PreviewHost { _ in
        LogTouchModal(person: PreviewStore.kateDetail().0) { _, _, _, _ in true }
    }
    .previewBoldText()
}

// Skipped (need a production change or only reachable by interaction):
// H1 launch-gate ProgressView, H3 Add from Contacts busy (private @State),
// H10 LogCatchUp tip (TipKit rules/datastore), H12 pull to refresh (private(set) isRefreshing),
// H26 swipe and context menu, H28 and H33 save-failed alerts (private @State, repo injection),
// H35 VoiceOver toast duration, H38 Start Fresh confirmation dialog (private @State),
// H40 privacy overlay (UIWindow subview).

// MARK: - Toasts (#452, #453)

#Preview("Home, P7 success toast with Forgot someone, AX5") {
    PreviewHost { context in
        HomeStateScreen(context: context)
            .onAppear {
                ToastCenter.shared.show("Logged a connection with 3 people (1 skipped)", actionTitle: "Forgot someone?")
            }
    }
    .dynamicTypeSize(.accessibility5)
}

#Preview("Home, P21 Remove Undo toast") {
    PreviewHost { context in
        HomeStateScreen(context: context)
            .onAppear {
                ToastCenter.shared.show("Removed Kate Bell", actionTitle: "Undo")
            }
    }
}

#Preview("Home, P8 already here toast") {
    PreviewHost { context in
        HomeStateScreen(context: context)
            .onAppear {
                ToastCenter.shared.show(ContactAccessAlerts.noNewContactsMessage)
            }
    }
}
#endif
