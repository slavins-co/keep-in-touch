//
//  EditTouchModal.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

struct EditTouchModal: View {
    @Environment(\.dismiss) private var dismiss

    let touch: TouchEvent
    let onSave: (TouchMethod, String?, TimeOfDay?) -> Void
    let onDelete: (() -> Void)?

    @State private var selectedMethod: TouchMethod
    @State private var notes: String
    @State private var selectedTimeOfDay: TimeOfDay?
    @State private var showDeleteConfirm: Bool

    /// `confirmingDelete` opens with the delete dialog up (previews).
    init(
        touch: TouchEvent,
        onSave: @escaping (TouchMethod, String?, TimeOfDay?) -> Void,
        onDelete: (() -> Void)? = nil,
        confirmingDelete: Bool = false
    ) {
        self.touch = touch
        self.onSave = onSave
        self.onDelete = onDelete
        _selectedMethod = State(initialValue: touch.method)
        _notes = State(initialValue: touch.notes ?? "")
        _selectedTimeOfDay = State(initialValue: touch.timeOfDay)
        _showDeleteConfirm = State(initialValue: confirmingDelete && onDelete != nil)
    }

    var body: some View {
        NavigationStack {
            Form {
                Text("Date: \(touch.at.formatted(date: .abbreviated, time: .omitted))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                TouchMethodPicker(selection: $selectedMethod)

                TouchTimeAndNotesFields(
                    selectedTimeOfDay: $selectedTimeOfDay,
                    notes: $notes
                )

                if onDelete != nil {
                    Section {
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            HStack {
                                Spacer()
                                Label("Delete Connection", systemImage: "trash")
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
            .navigationTitle("Edit Connection")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        onSave(selectedMethod, notes.isEmpty ? nil : notes, selectedTimeOfDay)
                        dismiss()
                    }
                }
            }
        }
    }
}
