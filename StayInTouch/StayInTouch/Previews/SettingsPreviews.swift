//
//  SettingsPreviews.swift
//  KeepInTouch
//
//  Design-audit previews for Settings and its screens (inventory S1-S41).
//  One preview per renderable state, named "Settings, S<n> <state>", in
//  inventory order. Skipped and merged ids are listed at the bottom.
//
//  Several Settings screens build their view models from
//  AppDependencies.shared (no injection seam), so those previews reseed the
//  shared in-memory-per-process store through PreviewStore.reseedShared.
//

#if DEBUG
import SwiftUI

// MARK: - Helpers

private let longNameSpec = PreviewSpec(
    name: PreviewFixtures.longName, nickname: "Max", cadence: "Monthly", daysSince: 41, method: .call,
    groups: ["Work", "Mentor", "Friend", "Family"], avatarHex: "#4ECDC4"
)

/// A host whose shared store (used by default-constructed view models) holds
/// the same people as the injected store.
@MainActor
private func sharedHost<Content: View>(
    _ specs: [PreviewSpec] = PreviewFixtures.allSpecs,
    pro: Bool = false,
    demoMode: Bool = false,
    gateway: PreviewStoreKitGateway? = nil,
    key: String,
    configure: @escaping (inout AppSettings) -> Void = { _ in },
    @ViewBuilder content: @escaping (PreviewContext) -> Content
) -> some View {
    PreviewHost(specs: specs, pro: pro, demoMode: demoMode, gateway: gateway) { context in
        let _: Void = PreviewStore.reseedShared(specs: specs, demoMode: demoMode, key: key, configure: configure)
        content(context)
    }
}

/// Settings root inside a navigation stack, as MainTabView presents it.
private struct SettingsRoot: View {
    var body: some View {
        NavigationStack { SettingsView() }
    }
}

/// Owns a SettingsViewModel built on the host store, after `configure` ran.
@MainActor
private struct ViewModelScreen<Content: View>: View {
    @StateObject private var viewModel: SettingsViewModel
    private let content: (SettingsViewModel) -> Content

    init(
        context: PreviewContext,
        configure: (inout AppSettings) -> Void = { _ in },
        @ViewBuilder content: @escaping (SettingsViewModel) -> Content
    ) {
        let repo = context.dependencies.settingsRepository
        if var settings = repo.fetch() {
            configure(&settings)
            try? repo.save(settings)
        }
        _viewModel = StateObject(wrappedValue: SettingsViewModel(dependencies: context.dependencies))
        self.content = content
    }

    var body: some View { content(viewModel) }
}

@MainActor private func notificationsScreen(configure: @escaping (inout AppSettings) -> Void = { _ in }) -> some View {
    PreviewHost { context in
        ViewModelScreen(context: context, configure: configure) { model in
            NavigationStack { NotificationSettingsView(viewModel: model) }
        }
    }
}

@MainActor private func dataScreen(pro: Bool = false, demoMode: Bool = false) -> some View {
    PreviewHost(pro: pro, demoMode: demoMode) { context in
        ViewModelScreen(context: context) { model in
            NavigationStack { DataSettingsView(viewModel: model) }
        }
    }
}

@MainActor private func statsScreen(
    range: StatsRange = .days30,
    eventDaysAgo: [Int]
) -> some View {
    PreviewHost(pro: true) { context in
        let _: Void = seedEvents(context.dependencies, daysAgo: eventDaysAgo)
        StatsScreen(context: context, range: range)
    }
}

@MainActor
private struct StatsScreen: View {
    @StateObject private var viewModel: StatsViewModel
    init(context: PreviewContext, range: StatsRange) {
        _viewModel = StateObject(wrappedValue: StatsViewModel(dependencies: context.dependencies, range: range))
    }
    var body: some View {
        NavigationStack { StatsView(viewModel: viewModel) }
    }
}

/// Logs touches at the given offsets for every tracked, unpaused person,
/// cycling through the methods. Skipped when events already exist.
@MainActor
private func seedEvents(_ deps: AppDependencies, daysAgo: [Int]) {
    guard deps.touchEventRepository.fetchAll(since: nil).isEmpty else { return }
    let methods = TouchMethod.allCases
    let now = Date()
    var events: [TouchEvent] = []
    for (personIndex, person) in deps.personRepository.fetchAll().enumerated() where !person.isPaused {
        for (eventIndex, days) in daysAgo.enumerated() {
            let at = Calendar.current.date(byAdding: .day, value: -(days + personIndex % 3), to: now) ?? now
            events.append(TouchEvent(
                id: UUID(), personId: person.id, at: at,
                method: methods[(personIndex + eventIndex) % methods.count],
                notes: nil, timeOfDay: nil, createdAt: at, modifiedAt: at
            ))
        }
    }
    try? deps.touchEventRepository.batchSave(events)
}

private func cadenceRow(_ name: String, days: Int, tracked: Int, expected: Int, actual: Int, ratio: Double?) -> StatsSnapshot.CadenceRow {
    StatsSnapshot.CadenceRow(id: UUID(), name: name, frequencyDays: days, trackedCount: tracked,
                             expected: expected, actual: actual, ratio: ratio)
}

private func sampleCadence(_ name: String, days: Int = 30, warning: Int = 5, isDefault: Bool = false) -> Cadence {
    Cadence(id: UUID(), name: name, frequencyDays: days, warningDays: warning, colorHex: nil,
            isDefault: isDefault, sortOrder: 1, createdAt: Date(), modifiedAt: Date())
}

private func sampleGroup(_ name: String) -> Group {
    Group(id: UUID(), name: name, colorHex: "#34C759", sortOrder: 1, createdAt: Date(), modifiedAt: Date())
}

private func exportPerson(_ name: String, cadence: String = "Monthly") -> ExportPerson {
    ExportPerson(
        id: UUID(), displayName: name, cadenceId: nil, cadenceName: cadence, groupIds: [], groupNames: ["Friend"],
        lastTouchAt: Date().addingTimeInterval(-86_400 * 12), isPaused: false, createdAt: Date(), modifiedAt: Date(),
        touchEvents: nil, birthday: nil, birthdayNotificationsEnabled: nil
    )
}

private func sampleImportPreview(empty: Bool = false) -> ImportPreview {
    let kate = exportPerson("Kate Bell")
    let anna = exportPerson("Anna Haro", cadence: "Weekly")
    let longOne = exportPerson(PreviewFixtures.longName)
    return ImportPreview(
        newPeople: empty ? [] : [kate, longOne],
        updatedPeople: empty ? [] : [anna],
        skippedCount: empty ? 0 : 3,
        touchEventCount: empty ? 0 : 42,
        newTouchEventCount: empty ? 0 : 30,
        newCadences: empty ? [] : [ExportCadence(id: UUID(), name: "Seasonal", frequencyDays: 120, warningDays: 14,
                                                 colorHex: nil, sortOrder: 5, isDefault: false)],
        newGroups: empty ? [] : [ExportGroup(id: UUID(), name: "Book Club", colorHex: "#FF9500", sortOrder: 5)],
        cadenceIdMap: [:],
        groupIdMap: [:],
        remappedIds: [:],
        ambiguousPeople: []
    )
}

// MARK: - Previews (inventory order)

#Preview("Settings, S1 typical, free") {
    sharedHost(key: "s1") { _ in SettingsRoot() }
}

#Preview("Settings, S2 people section, Pro") {
    sharedHost(pro: true, key: "s2") { _ in SettingsRoot() }
}

#Preview("Settings, S11 Pro row, price still loading") {
    sharedHost(gateway: PreviewStoreKitGateway(mode: .hang), key: "s11") { _ in SettingsRoot() }
}

#Preview("Settings, S9 help section, demo mode on") {
    sharedHost(demoMode: true, key: "s9") { _ in SettingsRoot() }
}

#Preview("Settings, S13 notifications, typical") {
    notificationsScreen()
}

#Preview("Settings, S16 notifications, daily reminders off") {
    notificationsScreen { $0.notificationsEnabled = false }
}

#Preview("Settings, S18 notifications, birthday reminders on") {
    notificationsScreen { settings in
        settings.birthdayNotificationsEnabled = true
        settings.birthdayIgnoreSnoozePause = true
    }
}

#Preview("Settings, S19 notifications, per day grouping, badge, hidden names") {
    notificationsScreen { settings in
        settings.notificationGrouping = .perDay
        settings.badgeCountShowDueSoon = true
        settings.hideContactNamesInNotifications = true
    }
}

#Preview("Settings, S20 data, typical, free") {
    dataScreen()
}

#Preview("Settings, S20 data, demo mode") {
    dataScreen(pro: true, demoMode: true)
}

#Preview("Settings, S24 import preview, new and updated") {
    ImportPreviewView(preview: sampleImportPreview(), onImport: { _ in }, onCancel: {})
}

#Preview("Settings, S24 import preview, nothing to import") {
    ImportPreviewView(preview: sampleImportPreview(empty: true), onImport: { _ in }, onCancel: {})
}

#Preview("Settings, S25 post-import match, linked and unlinked") {
    PreviewHost { context in
        ViewModelScreen(context: context) { model in
            PostImportMatchView(
                importResult: ImportResult(
                    importedPeople: [(UUID(), "Kate Bell"), (UUID(), "Anna Haro"), (UUID(), PreviewFixtures.longName)],
                    totalPeople: 3, cadencesCreated: 1, groupsCreated: 1
                ),
                matchSummary: ContactMatchSummary(
                    matched: 2,
                    unmatchedPeople: [(UUID(), PreviewFixtures.longName)],
                    total: 3,
                    matchedNames: ["Kate Bell", "Anna Haro"]
                ),
                viewModel: model,
                onDismiss: {}
            )
        }
    }
}

#Preview("Settings, S25 post-import match, all linked") {
    PreviewHost { context in
        ViewModelScreen(context: context) { model in
            PostImportMatchView(
                importResult: ImportResult(
                    importedPeople: [(UUID(), "Kate Bell"), (UUID(), "Anna Haro")],
                    totalPeople: 2, cadencesCreated: 0, groupsCreated: 0
                ),
                matchSummary: ContactMatchSummary(matched: 2, unmatchedPeople: [], total: 2, matchedNames: ["Kate Bell", "Anna Haro"]),
                viewModel: model,
                onDismiss: {}
            )
        }
    }
}

#Preview("Settings, S26 frequencies list, Pro") {
    sharedHost(pro: true, key: "s26") { _ in NavigationStack { ManageCadencesView() } }
}

#Preview("Settings, S26 frequencies list, free") {
    sharedHost(key: "s26") { _ in NavigationStack { ManageCadencesView() } }
}

#Preview("Settings, S29 frequency editor, new (Save disabled)") {
    CadenceEditorSheet(cadence: nil, existingNames: ["Weekly", "Monthly"], defaultSortOrder: 5, onSave: { _, _ in }, onCancel: {})
}

#Preview("Settings, S29 frequency editor, edit") {
    CadenceEditorSheet(
        cadence: sampleCadence("Close Friends", days: 21, warning: 4, isDefault: true),
        existingNames: ["Weekly", "Monthly"], defaultSortOrder: 5, onSave: { _, _ in }, onCancel: {}
    )
}

#Preview("Settings, S29 frequency editor, name over 50 characters") {
    CadenceEditorSheet(
        cadence: sampleCadence(String(repeating: "Long frequency name ", count: 3)),
        existingNames: ["Weekly"], defaultSortOrder: 5, onSave: { _, _ in }, onCancel: {}
    )
}

#Preview("Settings, S30 frequency contacts, with people") {
    sharedHost(key: "s30") { context in
        let cadence = context.dependencies.cadenceRepository.fetchAll().first { $0.name == "Bi-Weekly" } ?? sampleCadence("Bi-Weekly")
        NavigationStack { CadenceContactsView(cadence: AppDependencies.shared.cadenceRepository.fetchAll().first { $0.name == cadence.name } ?? cadence) }
    }
}

#Preview("Settings, S30 frequency contacts, empty") {
    sharedHost([], key: "s30-empty") { _ in
        NavigationStack { CadenceContactsView(cadence: AppDependencies.shared.cadenceRepository.fetchAll().first ?? sampleCadence("Weekly")) }
    }
}

#Preview("Settings, S31 groups list") {
    sharedHost(key: "s31") { _ in NavigationStack { ManageGroupsView() } }
}

#Preview("Settings, S32 group editor, new (Save disabled)") {
    GroupEditorSheet(group: nil, existingNames: ["Friend", "Family"], defaultSortOrder: 6, onSave: { _ in }, onCancel: {})
}

#Preview("Settings, S32 group editor, edit") {
    GroupEditorSheet(group: sampleGroup("Mentor"), existingNames: ["Friend", "Family"], defaultSortOrder: 6, onSave: { _ in }, onCancel: {})
}

#Preview("Settings, S33 group contacts, with people") {
    sharedHost(key: "s33") { _ in
        NavigationStack { GroupContactsView(group: AppDependencies.shared.groupRepository.fetchAll().first { $0.name == "Friend" } ?? sampleGroup("Friend")) }
    }
}

#Preview("Settings, S33 group contacts, empty") {
    sharedHost([], key: "s33-empty") { _ in
        NavigationStack { GroupContactsView(group: AppDependencies.shared.groupRepository.fetchAll().first ?? sampleGroup("Friend")) }
    }
}

#Preview("Settings, S34 add contacts to frequency") {
    PreviewHost { context in
        AddContactsToCadenceView(available: context.dependencies.personRepository.fetchAll(), onSave: { _ in }, onCancel: {})
    }
}

#Preview("Settings, S34 add contacts to group") {
    PreviewHost { context in
        AddContactsToGroupView(available: context.dependencies.personRepository.fetchAll(), onSave: { _ in }, onCancel: {})
    }
}

#Preview("Settings, S35 paused contacts") {
    sharedHost(pro: true, key: "s35") { _ in NavigationStack { PausedContactsView() } }
}

#Preview("Settings, S35 paused contacts, empty") {
    sharedHost(PreviewFixtures.allSpecs.filter { !$0.paused }, pro: true, key: "s35-empty") { _ in
        NavigationStack { PausedContactsView() }
    }
}

#Preview("Settings, S36 snoozed contacts") {
    sharedHost(pro: true, key: "s36") { _ in NavigationStack { SnoozedContactsView() } }
}

#Preview("Settings, S36 snoozed contacts, empty") {
    sharedHost(PreviewFixtures.allSpecs.filter { $0.snoozedForDays == nil }, pro: true, key: "s36-empty") { _ in
        NavigationStack { SnoozedContactsView() }
    }
}

#Preview("Settings, S37 stats, 30 days") {
    statsScreen(eventDaysAgo: [2, 6, 11, 17, 24])
}

#Preview("Settings, S37 stats, 90 days") {
    statsScreen(range: .days90, eventDaysAgo: [3, 12, 25, 41, 58, 77])
}

#Preview("Settings, S38 stats, no data yet") {
    PreviewHost(specs: [], pro: true) { context in
        StatsScreen(context: context, range: .days30)
    }
}

#Preview("Settings, S38 stats, no connections in range") {
    statsScreen(eventDaysAgo: [50, 70])
}

#Preview("Settings, S39 cadence performance chart, rows") {
    ScrollView {
        CadencePerformanceChart(
            rows: [
                cadenceRow("Weekly", days: 7, tracked: 4, expected: 16, actual: 18, ratio: 1.12),
                cadenceRow("Monthly", days: 30, tracked: 9, expected: 9, actual: 6, ratio: 0.67),
                cadenceRow("Quarterly", days: 90, tracked: 0, expected: 0, actual: 0, ratio: nil),
            ],
            range: .days30
        )
        .padding()
    }
    .background(DS.Colors.groupedBackground)
}

#Preview("Settings, S39 cadence performance chart, no cadences") {
    ScrollView {
        CadencePerformanceChart(rows: [], range: .days30).padding()
    }
    .background(DS.Colors.groupedBackground)
}

#Preview("Settings, S40 method breakdown chart, donut") {
    ScrollView {
        MethodBreakdownChart(
            rows: [
                StatsSnapshot.MethodRow(method: .text, count: 12, percent: 0.4),
                StatsSnapshot.MethodRow(method: .call, count: 9, percent: 0.3),
                StatsSnapshot.MethodRow(method: .irl, count: 6, percent: 0.2),
                StatsSnapshot.MethodRow(method: .email, count: 3, percent: 0.1),
            ],
            totalEvents: 30
        )
        .padding()
    }
    .background(DS.Colors.groupedBackground)
}

#Preview("Settings, S40 method breakdown chart, no connections") {
    ScrollView {
        MethodBreakdownChart(rows: [], totalEvents: 0).padding()
    }
    .background(DS.Colors.groupedBackground)
}

#Preview("Settings, Bold Text, root") {
    sharedHost(key: "bold") { _ in SettingsRoot() }
        .previewBoldText()
}

// Skipped or merged:
// S3 last sync line / "Checking contacts..." : state sits in SettingsViewModel
//    (private sync call); root renders the idle line (S1).
// S4 Add from Contacts outcomes, S6 import-step sheets, S15 denied alert: need
//    CNContactStore / notification authorization; cannot be forced without a
//    production change (also contacts-denied and notifications-denied S14).
// S5 Start Fresh dialog, S7 import success banner, S10 Reset Tips alert, S17
//    time/day sheets, S21 export dialog, S22 importing spinner, S23 import
//    alerts and paywall, S27 + button, S28 delete alerts, S31 Delete Group
//    alert, S35/S36 alerts and date sheet: private @State presentation flags.
// S12 About: part of the S1 root. S41 SettingsLayout: enums, no view; covered
//    by the S1 render.
// S37 loading: StatsViewModel.loadState is private(set); first frame equals S38.

// MARK: - Dialogs (#453)

// The dialog itself is a system presentation; a live preview shows it.
#Preview("Settings, P8 resume dialog host on Paused") {
    sharedHost(pro: true, key: "s35-resume") { _ in NavigationStack { PausedContactsView(confirmingResume: true) } }
}
// MARK: - Manage lists (#468)

/// Clears the shared store's groups, so Manage Groups shows its empty state.
@MainActor
private struct NoGroupsScreen: View {
    init() {
        let repo = AppDependencies.shared.groupRepository
        for group in repo.fetchAll() { try? repo.delete(id: group.id) }
    }

    var body: some View { NavigationStack { ManageGroupsView() } }
}

#Preview("Settings, S31 groups list, empty") {
    sharedHost(key: "s31-empty") { _ in NoGroupsScreen() }
}

#Preview("Settings, S29 frequency editor, the default") {
    CadenceEditorSheet(
        cadence: sampleCadence("Weekly", days: 7, warning: 2, isDefault: true),
        isEffectiveDefault: true,
        existingNames: ["Weekly", "Monthly"], defaultSortOrder: 5, onSave: { _, _ in }, onCancel: {}
    )
}
#endif
