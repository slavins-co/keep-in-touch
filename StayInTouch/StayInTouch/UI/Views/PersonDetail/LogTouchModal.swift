//
//  LogTouchModal.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

struct LogTouchModal: View {
    @Environment(\.dismiss) private var dismiss

    @State private var selectedMethod: TouchMethod = .text
    @State private var notes = ""
    @State private var touchDate = Date()
    @State private var selectedTimeOfDay: TimeOfDay?

    @State private var showSaveFailed = false

    /// Returns true when the touch was saved. The sheet stays open on false,
    /// so typed notes are not lost (#369).
    let onSave: (TouchMethod, String?, Date, TimeOfDay?) -> Bool

    var body: some View {
        NavigationStack {
            Form {
                TouchMethodPicker(selection: $selectedMethod)

                DatePicker("Date", selection: $touchDate, in: ...Date(), displayedComponents: .date)

                TouchTimeAndNotesFields(
                    selectedTimeOfDay: $selectedTimeOfDay,
                    notes: $notes
                )
            }
            .navigationTitle("Log a connection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if onSave(selectedMethod, notes.isEmpty ? nil : notes, touchDate, selectedTimeOfDay) {
                            dismiss()
                        } else {
                            showSaveFailed = true
                        }
                    }
                }
            }
        }
        .alert("Couldn't save", isPresented: $showSaveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your notes are still here. Please try again.")
        }
        .presentationDetents([.medium, .large])
    }
}
