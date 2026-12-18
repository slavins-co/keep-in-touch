//
//  AddContactsToGroupView.swift
//  KeepInTouch
//
//  Created by Codex on 2/3/26.
//

import SwiftUI

struct AddContactsToGroupView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.showsNicknames) private var showsNicknames
    @Environment(\.editMode) private var editMode

    let available: [Person]
    let onSave: ([UUID]) -> Void
    let onCancel: () -> Void

    @State private var selection: Set<UUID> = []

    var body: some View {
        NavigationStack {
            List(available, id: \.id, selection: $selection) { person in
                Text(person.shownName(showsNicknames: showsNicknames))
            }
            .navigationTitle("Add contacts")
            .navigationBarTitleDisplayMode(.inline)
            .environment(\.editMode, .constant(.active))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        onCancel()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add") {
                        onSave(Array(selection))
                        dismiss()
                    }
                    .disabled(selection.isEmpty)
                }
            }
        }
    }
}
