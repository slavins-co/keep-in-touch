//
//  BulkLogTouchModal.swift
//  KeepInTouch
//

import SwiftUI

/// The bulk log sheet's words (P15).
enum BulkLogCopy {
    /// A batch edit replaces the batch (I7), so it is titled as one.
    static func title(isBatchEdit: Bool) -> String {
        isBatchEdit ? "Edit this catch-up" : "Log a connection"
    }

    static func confirmTitle(isBatchEdit: Bool) -> String {
        isBatchEdit ? "Save changes" : "Done"
    }

    static func peopleLabel(count: Int) -> String {
        count == 1 ? "1 person" : "\(count) people"
    }
}

/// Sheet shown after the user commits a multi-person selection (P15). The
/// title leads the content, then the selected people as chips (each with a
/// remove badge, so a mistake can be fixed without going back to the
/// picker), then the same method, date, time of day and notes fields as
/// `LogTouchModal`.
struct BulkLogTouchModal: View {
    @Environment(\.dismiss) private var dismiss

    let initialPeople: [Person]
    /// Pre-filled state, used when the "Forgot someone?" chip re-opens
    /// the picker — the second commit carries the original date/method
    /// /notes/timeOfDay so adding one more person doesn't force users
    /// to retype.
    var initialMethod: TouchMethod = .irl
    var initialNotes: String = ""
    var initialDate: Date = Date()
    var initialTimeOfDay: TimeOfDay? = nil
    /// True when this commit replaces the prior batch ("Forgot someone?").
    let isBatchEdit: Bool

    /// Callback fires per Done. `(method, notes, date, timeOfDay, peopleIds)`.
    /// `peopleIds` reflects the current chip set (post any removals).
    /// Returns false when nothing was saved; the sheet then stays open.
    let onSave: (TouchMethod, String?, Date, TimeOfDay?, [UUID]) -> Bool
    /// Notifies the parent that the user removed someone from the chips,
    /// so the parent's selection state can stay in sync.
    let onRemove: (UUID) -> Void

    @State private var people: [Person]
    @State private var selectedMethod: TouchMethod
    @State private var notes: String
    @State private var touchDate: Date
    @State private var selectedTimeOfDay: TimeOfDay?
    @State private var showSaveFailed = false
    /// How the form opened (P16). The chips aren't part of it: removing one
    /// already updates the selection behind the sheet.
    private let startingDraft: TouchDraft
    private let confirmingDiscard: Bool

    /// `typedNotes` and `confirmingDiscard` open the sheet already edited,
    /// with the discard dialog up (previews).
    init(
        people: [Person],
        initialMethod: TouchMethod = .irl,
        initialNotes: String = "",
        initialDate: Date = Date(),
        initialTimeOfDay: TimeOfDay? = nil,
        isBatchEdit: Bool = false,
        typedNotes: String? = nil,
        confirmingDiscard: Bool = false,
        onSave: @escaping (TouchMethod, String?, Date, TimeOfDay?, [UUID]) -> Bool,
        onRemove: @escaping (UUID) -> Void
    ) {
        self.initialPeople = people
        self.initialMethod = initialMethod
        self.initialNotes = initialNotes
        self.initialDate = initialDate
        self.initialTimeOfDay = initialTimeOfDay
        self.isBatchEdit = isBatchEdit
        self.onSave = onSave
        self.onRemove = onRemove
        _people = State(initialValue: people)
        _selectedMethod = State(initialValue: initialMethod)
        _notes = State(initialValue: typedNotes ?? initialNotes)
        _touchDate = State(initialValue: initialDate)
        _selectedTimeOfDay = State(initialValue: initialTimeOfDay)
        self.confirmingDiscard = confirmingDiscard
        startingDraft = Self.startingDraft(
            method: initialMethod, notes: initialNotes, date: initialDate, timeOfDay: initialTimeOfDay
        )
    }

    /// A changed method, notes, date or time of day (P16).
    private var isDirty: Bool {
        TouchDraft(method: selectedMethod, notes: notes, date: touchDate, timeOfDay: selectedTimeOfDay) != startingDraft
    }

    /// New, the sheet opens on In person and today (I2); a batch edit opens
    /// on the batch it replaces.
    static func startingDraft(method: TouchMethod, notes: String, date: Date, timeOfDay: TimeOfDay?) -> TouchDraft {
        TouchDraft(method: method, notes: notes, date: date, timeOfDay: timeOfDay)
    }

    private var title: String { BulkLogCopy.title(isBatchEdit: isBatchEdit) }

    var body: some View {
        NavigationStack {
            Form {
                titleSection
                peopleSection
                TouchTimeAndNotesFields(
                    selectedTimeOfDay: $selectedTimeOfDay,
                    notes: $notes
                ) {
                    TouchMethodPicker(selection: $selectedMethod)
                    DatePicker("Date", selection: $touchDate, in: ...Date(), displayedComponents: .date)
                }
            }
            // Kept for VoiceOver and the app switcher; the bar stays empty.
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(removing: .title)
            .toolbar { toolbarContent }
        }
        .sensoryFeedback(.error, trigger: showSaveFailed) { _, failed in failed }
        .alert("Couldn't save", isPresented: $showSaveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your selection is still here. Try again.")
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(isDirty)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            DiscardGuardedCancelButton(isDirty: isDirty, confirming: confirmingDiscard) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button(BulkLogCopy.confirmTitle(isBatchEdit: isBatchEdit)) {
                let saved = onSave(
                    selectedMethod,
                    notes.isEmpty ? nil : notes,
                    touchDate,
                    selectedTimeOfDay,
                    people.map(\.id)
                )
                if !saved { showSaveFailed = true }
            }
            .fontWeight(.semibold)
            .disabled(people.isEmpty)
        }
    }

    /// The title leads the content (serif, wraps): "Edit this catch-up"
    /// beside "Save changes" truncates in the bar even at the default size.
    private var titleSection: some View {
        Section {
            Text(title)
                .font(DS.Typography.statusHeadline)
                .foregroundStyle(DS.Colors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
        }
    }

    private var peopleSection: some View {
        Section {
            if people.isEmpty {
                Text("No one selected")
                    .font(DS.Typography.meta)
                    .foregroundStyle(DS.Colors.secondaryText)
            } else {
                SelectedAvatarChips(people: people) { id in
                    people.removeAll { $0.id == id }
                    onRemove(id)
                }
                .listRowInsets(EdgeInsets())
            }
        } header: {
            Text(BulkLogCopy.peopleLabel(count: people.count))
                .font(DS.Typography.sectionLabel)
                .foregroundStyle(DS.Colors.secondaryText)
                .textCase(nil)
        }
    }
}
