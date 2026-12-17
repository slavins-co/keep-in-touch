//
//  LogTouchModal.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

struct LogTouchModal: View {
    @Environment(\.dismiss) private var dismiss

    /// The person being logged, named in the header row (P14).
    let person: Person

    @State private var selectedMethod: TouchMethod = .text
    @State private var notes: String
    @State private var touchDate = Date()
    @State private var selectedTimeOfDay: TimeOfDay?

    @State private var showSaveFailed = false
    /// How the form opened (P16): Text, no notes, today, no time of day.
    @State private var startingDraft = LogTouchModal.startingDraft(now: Date())
    private let confirmingDiscard: Bool

    /// Returns true when the touch was saved. The sheet stays open on false,
    /// so typed notes are not lost (#369).
    let onSave: (TouchMethod, String?, Date, TimeOfDay?) -> Bool

    /// `typedNotes` and `confirmingDiscard` open the sheet already typed in,
    /// with the discard dialog up (previews).
    init(
        person: Person,
        typedNotes: String = "",
        confirmingDiscard: Bool = false,
        onSave: @escaping (TouchMethod, String?, Date, TimeOfDay?) -> Bool
    ) {
        self.person = person
        self.confirmingDiscard = confirmingDiscard
        self.onSave = onSave
        _notes = State(initialValue: typedNotes)
    }

    var body: some View {
        NavigationStack {
            Form {
                LogSheetHeader(person: person)

                TouchTimeAndNotesFields(
                    selectedTimeOfDay: $selectedTimeOfDay,
                    notes: $notes
                ) {
                    TouchMethodPicker(selection: $selectedMethod)
                    DatePicker("Date", selection: $touchDate, in: ...Date(), displayedComponents: .date)
                }
            }
            .navigationTitle("Log a connection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    DiscardGuardedCancelButton(isDirty: isDirty, confirming: confirmingDiscard) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if onSave(selectedMethod, notes.isEmpty ? nil : notes, touchDate, selectedTimeOfDay) {
                            dismiss()
                        } else {
                            showSaveFailed = true
                        }
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .sensoryFeedback(.error, trigger: showSaveFailed) { _, failed in failed }
        .alert("Couldn't save", isPresented: $showSaveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your notes are still here. Please try again.")
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(isDirty)
    }

    /// Typed notes or a changed method, date or time (P16).
    private var isDirty: Bool {
        TouchDraft(method: selectedMethod, notes: notes, date: touchDate, timeOfDay: selectedTimeOfDay) != startingDraft
    }

    /// The log sheet opens on Text and today (I2).
    static func startingDraft(now: Date) -> TouchDraft {
        TouchDraft(method: .text, notes: "", date: now, timeOfDay: nil)
    }
}
