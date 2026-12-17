//
//  EditTouchModal.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

struct EditTouchModal: View {
    @Environment(\.dismiss) private var dismiss

    let person: Person
    let touch: TouchEvent
    let onSave: (TouchMethod, String?, TimeOfDay?) -> Void
    let onDelete: (() -> Void)?

    @State private var selectedMethod: TouchMethod
    @State private var notes: String
    @State private var selectedTimeOfDay: TimeOfDay?
    @State private var showDeleteConfirm: Bool
    private let startingDraft: TouchDraft
    private let confirmingDiscard: Bool

    /// `confirmingDelete` opens with the delete dialog up (previews).
    init(
        person: Person,
        touch: TouchEvent,
        onSave: @escaping (TouchMethod, String?, TimeOfDay?) -> Void,
        onDelete: (() -> Void)? = nil,
        confirmingDelete: Bool = false,
        confirmingDiscard: Bool = false
    ) {
        self.person = person
        self.touch = touch
        self.onSave = onSave
        self.onDelete = onDelete
        _selectedMethod = State(initialValue: touch.method)
        _notes = State(initialValue: touch.notes ?? "")
        _selectedTimeOfDay = State(initialValue: touch.timeOfDay)
        _showDeleteConfirm = State(initialValue: confirmingDelete && onDelete != nil)
        startingDraft = Self.startingDraft(for: touch)
        self.confirmingDiscard = confirmingDiscard
    }

    var body: some View {
        NavigationStack {
            Form {
                // The date shows in the header, read-only (I3).
                LogSheetHeader(person: person, date: touch.at)

                TouchTimeAndNotesFields(
                    selectedTimeOfDay: $selectedTimeOfDay,
                    notes: $notes
                ) {
                    TouchMethodPicker(selection: $selectedMethod)
                }

                if onDelete != nil {
                    Section {
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            HStack {
                                Spacer()
                                Label("Delete connection", systemImage: "trash")
                                Spacer()
                            }
                        }
                        .accessibilityLabel("Delete this connection")
                        .accessibilityHint("Permanently removes this connection entry")
                        // On the button, so the dialog rises from it (P8).
                        .confirmationDialog("Delete this connection?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                            Button("Delete connection", role: .destructive) {
                                Haptics.medium()
                                onDelete?()
                                dismiss()
                            }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("This can't be undone.")
                        }
                    }
                }
            }
            .navigationTitle("Edit connection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    DiscardGuardedCancelButton(isDirty: isDirty, confirming: confirmingDiscard) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(selectedMethod, notes.isEmpty ? nil : notes, selectedTimeOfDay)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .interactiveDismissDisabled(isDirty)
    }

    /// A changed method, notes or time of day (P16). The date can't change (I3).
    private var isDirty: Bool {
        TouchDraft(method: selectedMethod, notes: notes, date: nil, timeOfDay: selectedTimeOfDay) != startingDraft
    }

    static func startingDraft(for touch: TouchEvent) -> TouchDraft {
        TouchDraft(method: touch.method, notes: touch.notes ?? "", date: nil, timeOfDay: touch.timeOfDay)
    }
}
