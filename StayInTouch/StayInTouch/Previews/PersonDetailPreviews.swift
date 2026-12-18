//
//  PersonDetailPreviews.swift
//  KeepInTouch
//
//  Design-audit previews for Person detail and its sheets (inventory P1-P40).
//  One preview per renderable state, named "Detail, P<n> <state>", in
//  inventory order. Skipped ids are listed at the bottom of this file.
//
//  PersonDetailView builds its view model from AppDependencies.shared, so the
//  full screen renders in preview (walkthrough) mode with explicit data; that
//  mode hides the toolbar and shows Contact Settings inline below the history.
//  The Contact Settings sheet and the other sheets render as their own views on
//  the host's in-memory store (normal mode).
//

#if DEBUG
import SwiftUI

// MARK: - Helpers

/// The real PersonDetailView in preview mode; it hosts its own toast.
private struct DetailScreen: View {
    let person: Person
    let data: PersonDetailViewModel.PreviewData
    var body: some View {
        NavigationStack {
            PersonDetailView(person: person, mode: .preview(data))
        }
    }
}

private let fixtureGroupNames = ["Friend", "Work", "Mentor", "Family", "Neighbor"]

/// Builds a person plus detail data. `daysSince` drives lastTouchAt and the
/// event list is independent so history and hero can be varied separately.
private func detailData(
    name: String = "Kate Bell",
    nickname: String? = nil,
    cadenceName: String = "Bi-Weekly",
    cadenceDays: Int = 14,
    warningDays: Int = 3,
    daysSince: Int? = 4,
    events: [PreviewTouch] = Array(PreviewFixtures.kateHistory),
    note: String? = PreviewFixtures.longNote,
    groupCount: Int = 1,
    phone: String? = "(555) 564-8583",
    email: String? = "kate-bell@mac.com",
    contactBirthday: Birthday? = nil,
    mutate: (inout Person) -> Void = { _ in }
) -> (Person, PersonDetailViewModel.PreviewData) {
    let now = Date()
    let calendar = Calendar.current
    let cadence = Cadence(id: UUID(), name: cadenceName, frequencyDays: cadenceDays, warningDays: warningDays, colorHex: nil,
                          isDefault: true, sortOrder: 1, createdAt: now, modifiedAt: now)
    let groups: [Group] = fixtureGroupNames.prefix(groupCount).enumerated().map { index, groupName in
        Group(id: UUID(), name: groupName, colorHex: "#34C759", sortOrder: index, createdAt: now, modifiedAt: now)
    }
    let personId = UUID()
    let touchEvents: [TouchEvent] = events.map { touch in
        let at = calendar.date(byAdding: .day, value: -touch.daysAgo, to: now) ?? now
        return TouchEvent(id: UUID(), personId: personId, at: at, method: touch.method, notes: touch.note,
                          timeOfDay: touch.timeOfDay.flatMap(TimeOfDay.init(rawValue:)), createdAt: at, modifiedAt: at)
    }
    let last: Date? = daysSince.flatMap { calendar.date(byAdding: .day, value: -$0, to: now) }
    var person = Person(
        identity: Person.Identity(id: personId, displayName: name, nickname: nickname,
                                  initials: InitialsBuilder.initials(for: name), avatarColor: "#AA96DA"),
        cadenceId: cadence.id,
        groupIds: groups.map(\.id),
        isPaused: false,
        isTracked: true,
        birthday: Birthday(month: 1, day: 20, year: nil),
        touchState: Person.TouchState(
            lastTouchAt: last,
            lastTouchMethod: last == nil ? nil : .text,
            nextTouchNotes: note,
            cadenceAddedAt: calendar.date(byAdding: .day, value: -200, to: now)
        ),
        notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
        metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: now, modifiedAt: now, sortOrder: 0)
    )
    mutate(&person)
    let data = PersonDetailViewModel.PreviewData(
        cadence: cadence, cadences: [cadence], groups: groups, touchEvents: touchEvents,
        phone: phone, email: email, contactBirthday: contactBirthday
    )
    return (person, data)
}

@MainActor
private func detailPreview(_ built: (Person, PersonDetailViewModel.PreviewData)) -> some View {
    PreviewHost(specs: []) { _ in
        DetailScreen(person: built.0, data: built.1)
    }
}

/// Contact Settings sheet content (normal mode) on the host's store, in the
/// same shell the detail view presents.
@MainActor
private struct SettingsSheetScreen: View {
    @StateObject private var viewModel: PersonDetailViewModel

    init(
        context: PreviewContext,
        contactBirthday: Birthday? = nil,
        mutate: (inout Person, AppDependencies) -> Void = { _, _ in }
    ) {
        let deps = context.dependencies
        var stored = deps.personRepository.fetchAll().first { $0.displayName == "Kate Bell" }
            ?? deps.personRepository.fetchAll().first
        if var person = stored {
            // Reset first: in-memory stores can carry state between preview runs.
            person.customBreachTime = nil
            person.snoozedUntil = nil
            person.customDueDate = nil
            person.notificationsMuted = false
            person.birthdayNotificationsEnabled = true
            person.isPaused = false
            person.birthday = nil
            person.groupIds = deps.groupRepository.fetchAll().filter { $0.name == "Friend" }.map(\.id)
            mutate(&person, deps)
            try? deps.personRepository.save(person)
            stored = person
        }
        let model: PersonDetailViewModel
        if let person = stored {
            model = PersonDetailViewModel(person: person, dependencies: deps)
        } else {
            model = PersonDetailViewModel(person: PreviewStore.kateDetail().0, dependencies: deps)
        }
        model.contactBirthday = contactBirthday
        _viewModel = StateObject(wrappedValue: model)
    }

    var body: some View {
        NavigationStack {
            PersonSettingsSection(
                viewModel: viewModel,
                settingsExpanded: .constant(true),
                onAction: { _ in },
                collapsible: false
            )
            .navigationTitle("Contact settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {}
                }
            }
        }
        .tint(DS.Colors.ink)
    }
}

/// An editor pushed inside the Contact Settings sheet (P20): the sheet's
/// root under it, the editor on top, as the sheet shows it.
@MainActor
private struct PushedSettingsScreen<Destination: View>: View {
    let route: ContactSettingsRoute
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationStack(path: .constant([route])) {
            Form { EmptyView() }
                .navigationTitle("Contact settings")
                .navigationBarTitleDisplayMode(.inline)
                .navigationDestination(for: ContactSettingsRoute.self) { _ in destination() }
        }
        .tint(DS.Colors.ink)
    }
}

private func daysFromNow(_ days: Int) -> Date {
    Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date()
}

private let longEventNote = PreviewFixtures.longNote

private let manyEvents: [PreviewTouch] = [
    PreviewTouch(method: .text, daysAgo: 4, timeOfDay: "Evening", note: "Sent the photos from the reunion"),
    PreviewTouch(method: .call, daysAgo: 18, note: "Caught up on her move"),
    PreviewTouch(method: .irl, daysAgo: 33, timeOfDay: "Morning", note: "Coffee at the usual place"),
    PreviewTouch(method: .facetime, daysAgo: 50),
    PreviewTouch(method: .email, daysAgo: 64, note: "Shared the recipe"),
    PreviewTouch(method: .text, daysAgo: 80),
    PreviewTouch(method: .call, daysAgo: 101),
    PreviewTouch(method: .text, daysAgo: 120, note: "Birthday text"),
    PreviewTouch(method: .irl, daysAgo: 150),
    PreviewTouch(method: .call, daysAgo: 190),
]

// MARK: - Previews (inventory order)

// Also covers P38 (walkthrough preview mode: same view, settings inline below the history).
#Preview("Detail, P1 typical") {
    detailPreview(detailData(daysSince: 4, events: manyEvents))
}

#Preview("Detail, P2 overdue") {
    detailPreview(detailData(daysSince: 23))
}

#Preview("Detail, P3 due today") {
    detailPreview(detailData(daysSince: 14))
}

#Preview("Detail, P4 paused") {
    detailPreview(detailData(daysSince: 30) { $0.isPaused = true })
}

#Preview("Detail, P5 snoozed") {
    detailPreview(detailData(daysSince: 20) { $0.snoozedUntil = daysFromNow(5) })
}

#Preview("Detail, P6 contact unavailable") {
    detailPreview(detailData(daysSince: 20, phone: nil, email: nil) { $0.contactUnavailable = true })
}

// Also covers P18 (empty history, "No connections yet").
#Preview("Detail, P7 never logged") {
    detailPreview(detailData(daysSince: nil, events: [], note: nil))
}

// The postmark (#454, P5): the typical state (P1) shows a touch this year
// and P7 shows none. These two cover an earlier year and a fresh start,
// which moves the headline but writes no event (I19), so the postmark keeps
// the newest real touch (Q1).
#Preview("Detail, P5 postmark, touch last year") {
    let lastYear = (Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1) + 20
    return detailPreview(detailData(daysSince: lastYear, events: [
        PreviewTouch(method: .email, daysAgo: lastYear, note: "Holiday card"),
    ]) { $0.lastTouchMethod = .email })
}

#Preview("Detail, P5 postmark, after fresh start") {
    detailPreview(detailData(daysSince: 0, events: [
        PreviewTouch(method: .call, daysAgo: 52, note: "Caught up on her move"),
    ]) { $0.lastTouchMethod = .call })
}

#Preview("Detail, P8 birthday today") {
    detailPreview(detailData(daysSince: 4) { person in
        let today = Calendar.current.dateComponents([.month, .day], from: Date())
        person.birthday = Birthday(month: today.month ?? 1, day: today.day ?? 1, year: nil)
    })
}

#Preview("Detail, P9 long name, nickname, 5 groups") {
    detailPreview(detailData(name: PreviewFixtures.longName, nickname: "Max", daysSince: 41, groupCount: 5))
}

#Preview("Detail, P9b long name, nickname, setting off") {
    detailPreview(detailData(name: PreviewFixtures.longName, nickname: "Max", daysSince: 41, groupCount: 5))
        .environment(\.showsNicknames, false)
}

#Preview("Detail, P11 no phone, no email") {
    detailPreview(detailData(daysSince: 4, phone: nil, email: nil))
}

#Preview("Detail, P14 accessibility size") {
    detailPreview(detailData(daysSince: 4, events: manyEvents))
        .dynamicTypeSize(.accessibility3)
}

#Preview("Detail, P17 notes empty") {
    detailPreview(detailData(daysSince: 4, note: nil))
}

#Preview("Detail, P17 notes at limit") {
    let limit = String(String(repeating: PreviewFixtures.longNote + " ", count: 4)
        .prefix(PersonConversationContextCard.maxLength))
    return detailPreview(detailData(daysSince: 4, note: limit))
}

// Two events: no See All / Hide. More than three (See All) shows in P1.
#Preview("Detail, P19 two events") {
    detailPreview(detailData(daysSince: 4, events: Array(manyEvents.prefix(2))))
}

#Preview("Detail, P20 long note, large text") {
    detailPreview(detailData(daysSince: 4, events: [
        PreviewTouch(method: .facetime, daysAgo: 4, timeOfDay: "Evening", note: longEventNote),
        PreviewTouch(method: .irl, daysAgo: 30, timeOfDay: "Afternoon", note: "Short note"),
        PreviewTouch(method: .text, daysAgo: 60),
    ]))
    .dynamicTypeSize(.xxxLarge)
}

#Preview("Detail, P22 edit connection sheet") {
    let data = detailData(events: manyEvents)
    let touch = data.1.touchEvents[0]
    return PreviewHost(specs: []) { _ in
        EditTouchModal(person: data.0, touch: touch, onSave: { _, _, _ in }, onDelete: {})
    }
}

#Preview("Detail, P26 contact settings") {
    PreviewHost(pro: true) { context in
        SettingsSheetScreen(context: context)
    }
}

// Also covers the locked rows of the free user (lock plus paywall on Reminder date, Custom time, Snooze, Pause).
#Preview("Detail, P27 contact settings, free user") {
    PreviewHost { context in
        SettingsSheetScreen(context: context)
    }
}

#Preview("Detail, P27 contact settings, free user with existing snooze") {
    PreviewHost { context in
        SettingsSheetScreen(context: context) { person, _ in person.snoozedUntil = daysFromNow(6) }
    }
}

#Preview("Detail, P28 contact settings, snoozed") {
    PreviewHost(pro: true) { context in
        SettingsSheetScreen(context: context) { person, _ in person.snoozedUntil = daysFromNow(6) }
    }
}

#Preview("Detail, P29 contact settings, custom due date") {
    PreviewHost(pro: true) { context in
        SettingsSheetScreen(context: context) { person, _ in person.customDueDate = daysFromNow(10) }
    }
}

#Preview("Detail, P30 contact settings, birthday from Contacts") {
    PreviewHost(pro: true) { context in
        SettingsSheetScreen(context: context, contactBirthday: Birthday(month: 6, day: 3, year: nil)) { person, _ in
            person.birthday = nil
        }
    }
}

#Preview("Detail, P31 contact settings, four groups, custom time") {
    PreviewHost(pro: true) { context in
        SettingsSheetScreen(context: context) { person, deps in
            person.groupIds = deps.groupRepository.fetchAll().prefix(4).map(\.id)
            person.customBreachTime = LocalTime(hour: 18, minute: 30)
        }
    }
}

#Preview("Detail, P32 contact settings, muted") {
    PreviewHost(pro: true) { context in
        SettingsSheetScreen(context: context) { person, _ in
            person.notificationsMuted = true
            person.birthdayNotificationsEnabled = false
            person.birthday = Birthday(month: 1, day: 20, year: nil)
        }
    }
}

#Preview("Detail, P33 cadence picker") {
    PreviewHost { context in
        PushedSettingsScreen(route: .frequency) {
            CadencePickerSheet(
                cadences: context.dependencies.cadenceRepository.fetchAll(),
                selectedId: context.dependencies.cadenceRepository.fetchAll().first?.id ?? UUID(),
                isPushed: true,
                onSelect: { _ in }
            )
        }
    }
}

#Preview("Detail, P34 groups, none") {
    PreviewHost { _ in
        PushedSettingsScreen(route: .groups) {
            GroupManagerSheet(groups: [], selectedIds: [], isPushed: true,
                              onAdd: { _ in }, onRemove: { _ in }, onNewGroup: {})
        }
    }
}

#Preview("Detail, P34 groups, selected") {
    PreviewHost { context in
        let groups = context.dependencies.groupRepository.fetchAll()
        PushedSettingsScreen(route: .groups) {
            GroupManagerSheet(groups: groups, selectedIds: Set(groups.prefix(2).map(\.id)), isPushed: true,
                              onAdd: { _ in }, onRemove: { _ in })
        }
    }
}

#Preview("Detail, P35 birthday editor, new") {
    PreviewHost(specs: []) { _ in
        PushedSettingsScreen(route: .birthday) {
            BirthdayEditorSheet(birthday: nil, isPushed: true, onSave: { _ in }, onClear: {})
        }
    }
}

#Preview("Detail, P35 birthday editor, existing") {
    PreviewHost(specs: []) { _ in
        BirthdayEditorSheet(birthday: Birthday(month: 2, day: 29, year: nil), onSave: { _ in }, onClear: {})
    }
}

#Preview("Detail, P37 paywall from snooze") {
    PreviewHost { _ in
        PaywallView(source: "snooze")
    }
}

#Preview("Detail, P39 removed toast with Undo") {
    PreviewHost(specs: []) { _ in
        DetailScreen(person: detailData().0, data: detailData().1)
            .onAppear {
                ToastCenter.shared.show("Removed Kate Bell", actionTitle: "Undo")
            }
    }
}

#Preview("Detail, P39 restore failure toast") {
    PreviewHost(specs: []) { _ in
        DetailScreen(person: detailData().0, data: detailData().1)
            .onAppear {
                ToastCenter.shared.showError(AppError(message: "Couldn't restore this contact."))
            }
    }
}

// MARK: - Bold Text

#Preview("Detail, Bold Text, typical") {
    detailPreview(detailData(daysSince: 23))
        .previewBoldText()
}

#Preview("Detail, Bold Text, contact settings") {
    PreviewHost(pro: true) { context in
        SettingsSheetScreen(context: context)
    }
    .previewBoldText()
}

// Skipped (need a production change or only reachable by interaction):
// P10 photo vs initials (ContactPhotoView needs a real CNContact; initials draw in every render above),
// P12 Call and Message menus, P13 quickActionMessage banner (log failure needs an injected repository),
// P15 quick-action undo banner and P16 phone and email chooser dialogs (private @State / viewModel flags on a normal-mode view),
// P21 timeline row menu, P23 delete-connection alert (private @State in EditTouchModal),
// P24 detail alerts (private activeAlert), P25 toolbar Edit and More menu (hidden in preview mode;
//   normal mode reads AppDependencies.shared, not the in-memory store),
// P36 datePickerSheet (private function on PersonDetailView), P40 system contact picker (UIKit).

// MARK: - Toasts and dialogs (#452, #453)

#Preview("Detail, P7 quick-action Undo toast") {
    PreviewHost(specs: []) { _ in
        DetailScreen(person: detailData().0, data: detailData().1)
            .onAppear {
                ToastCenter.shared.show(PersonDetailView.quickActionUndoMessage(for: .text), actionTitle: "Undo")
            }
    }
}

// The dialog itself is a system presentation; a live preview shows it.
#Preview("Detail, P8 delete connection dialog host") {
    let data = detailData(events: manyEvents)
    let touch = data.1.touchEvents[0]
    return PreviewHost(specs: []) { _ in
        EditTouchModal(person: data.0, touch: touch, onSave: { _, _, _ in }, onDelete: {}, confirmingDelete: true)
    }
}

// MARK: - Title block, actions and ledger (#461 #462, P17-P19)
// Appended so the earlier preview indexes stay stable for renders.

#Preview("Detail, P17 never logged, not yet due") {
    detailPreview(detailData(cadenceDays: 365, daysSince: nil, events: [], note: nil))
}

#Preview("Detail, P17 birthday tomorrow") {
    detailPreview(detailData(daysSince: 4) { person in
        let tomorrow = Calendar.current.dateComponents([.month, .day], from: daysFromNow(1))
        person.birthday = Birthday(month: tomorrow.month ?? 1, day: tomorrow.day ?? 1, year: nil)
    })
}

#Preview("Detail, P18 phone, no email") {
    detailPreview(detailData(daysSince: 4, email: nil))
}

#Preview("Detail, P18 accessibility size AX5") {
    detailPreview(detailData(daysSince: 4, events: manyEvents))
        .dynamicTypeSize(.accessibility5)
}

#Preview("Detail, P19 two events across a year change") {
    let intoLastYear = (Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1) + 15
    return detailPreview(detailData(daysSince: 3, events: [
        PreviewTouch(method: .text, daysAgo: 3, timeOfDay: "Evening", note: "Sent the photos from the reunion"),
        PreviewTouch(method: .call, daysAgo: intoLastYear, note: "Birthday call"),
        PreviewTouch(method: .irl, daysAgo: intoLastYear + 380, timeOfDay: "Morning"),
    ], note: "Ask about the new job"))
}
#endif
