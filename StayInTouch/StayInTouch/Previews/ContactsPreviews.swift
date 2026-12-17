//
//  ContactsPreviews.swift
//  KeepInTouch
//
//  Design-audit previews for the Contacts tab (inventory C1-C9), updated for
//  P30 (#458): the register, the system A-Z index, the empty state with
//  "Add from Contacts", and the Add Contacts picker. One preview per
//  renderable state, named "Contacts, C<n> <state>", in inventory order.
//  Skipped and merged ids are listed at the bottom.
//

#if DEBUG
import SwiftUI

// MARK: - Helpers

/// The real ContactsListView on a host store, inside a tab bar like the app.
@MainActor
private struct ContactsStateScreen: View {
    @StateObject private var viewModel: HomeViewModel
    @StateObject private var selection: SelectionCoordinator
    private let showsActionBar: Bool
    private let showsRecent: Bool

    init(
        context: PreviewContext,
        showsRecent: Bool = false,
        showsActionBar: Bool = false,
        configure: @escaping @MainActor (HomeViewModel, SelectionCoordinator) -> Void = { _, _ in }
    ) {
        self.showsRecent = showsRecent
        self.showsActionBar = showsActionBar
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
        TabView(selection: .constant(1)) {
            Text("Home").tabItem { Label("Home", systemImage: "house") }.tag(0)
            ContactsListView(viewModel: viewModel, selectionCoordinator: selection, recentGroups: recentGroups, selectPerson: { _ in })
                .tabItem { Label("Contacts", systemImage: "person.2") }
                .tag(1)
            Text("Settings").tabItem { Label("Settings", systemImage: "gearshape") }.tag(2)
        }
        .tint(DS.Colors.accent)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsActionBar {
                SelectionActionBar(count: selection.count, onCancel: {}, onCommit: {})
                    .padding(.bottom, 49)
            }
        }
    }
}

private let longNameSpec = PreviewSpec(
    name: PreviewFixtures.longName, nickname: "Max", cadence: "Monthly", daysSince: 41, method: .call,
    groups: ["Work", "Mentor", "Friend", "Family"], avatarHex: "#4ECDC4"
)

/// 100 obviously fake people spread across A-Z plus "#", so the system
/// section index has letters to show (P30).
private var alphabetSpecs: [PreviewSpec] {
    let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ#")
    return PreviewFixtures.hundredSpecs.enumerated().map { index, spec in
        let letter = letters[index % letters.count]
        let name = letter == "#" ? "42 Fixture \(index + 1)" : "\(letter)\(String(letter).lowercased())x Fixture \(index + 1)"
        var copy = PreviewSpec(name: name, cadence: spec.cadence, daysSince: spec.daysSince, method: spec.method, groups: spec.groups)
        copy.avatarHex = spec.avatarHex
        return copy
    }
}

@MainActor
private func contactsScreen(
    _ specs: [PreviewSpec],
    showsRecent: Bool = false,
    showsActionBar: Bool = false,
    configure: @escaping @MainActor (HomeViewModel, SelectionCoordinator) -> Void = { _, _ in }
) -> some View {
    PreviewHost(specs: specs) { context in
        ContactsStateScreen(context: context, showsRecent: showsRecent, showsActionBar: showsActionBar, configure: configure)
    }
}

// MARK: - Previews (inventory order)

#Preview("Contacts, C1 empty, no people (also C5 Select disabled, C9)") {
    contactsScreen([])
}

#Preview("Contacts, C3 typical, 100 people, A-Z index") {
    contactsScreen(alphabetSpecs)
}

#Preview("Contacts, C4 row states") {
    contactsScreen(PreviewFixtures.allSpecs)
}

#Preview("Contacts, C5 select mode, recent groups, action bar") {
    contactsScreen(PreviewFixtures.allSpecs, showsRecent: true, showsActionBar: true) { model, coordinator in
        coordinator.enter(origin: .people)
        coordinator.selection = Set(model.allPeople.prefix(3).map(\.id))
    }
}

#Preview("Contacts, C6 Dynamic Type xLarge, long name") {
    contactsScreen([longNameSpec] + PreviewFixtures.allSpecs.prefix(6))
        .dynamicTypeSize(.xLarge)
}

#Preview("Contacts, C6 Dynamic Type accessibility1, long name") {
    contactsScreen([longNameSpec] + PreviewFixtures.allSpecs.prefix(6))
        .dynamicTypeSize(.accessibility1)
}

#Preview("Contacts, C7 Dynamic Type accessibility3, index scrubber") {
    contactsScreen(alphabetSpecs)
        .dynamicTypeSize(.accessibility3)
}

#Preview("Contacts, Bold Text, list") {
    contactsScreen(PreviewFixtures.allSpecs)
        .previewBoldText()
}

#Preview("Contacts, Add Contacts picker, A-Z index") {
    PreviewHost(specs: PreviewFixtures.nearCapSpecs) { _ in
        NewContactsPickerView(
            contacts: alphabetSpecs.enumerated().map { index, spec in
                ContactSummary(
                    identifier: "picker-\(index)",
                    displayName: spec.name,
                    nickname: spec.nickname,
                    initials: String(spec.name.prefix(1))
                )
            },
            currentTrackedCount: { ProConfig.freeContactLimit - 1 },
            capSource: "contacts",
            onImport: { _ in },
            onCancel: {}
        )
    }
}

// Skipped (need a production change):
// C2 search with no results: search text lives in a private @StateObject
//    (ContactsListViewModel) in ContactsListView and `.searchable` cannot be
//    driven from outside.
// C8 PersonDetail from the Contacts tab: same sheet as P1 (PersonDetailPreviews).
// C9 is the same render as C1 (wording compared against H2).
#endif
