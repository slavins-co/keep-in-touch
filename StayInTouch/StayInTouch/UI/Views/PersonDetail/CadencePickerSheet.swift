//
//  CadencePickerSheet.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

/// The frequency list. Pushed inside the Contact Settings sheet (P20,
/// `isPushed`), or a sheet of its own from the walkthrough's inline zone.
struct CadencePickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let cadences: [Cadence]
    let selectedId: UUID
    var isPushed = false
    let onSelect: (UUID) -> Void

    var body: some View {
        if isPushed {
            list
        } else {
            NavigationStack {
                list
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { dismiss() }
                        }
                    }
            }
        }
    }

    private var list: some View {
        List(cadences, id: \.id) { cadence in
            Button {
                // Changing the cadence resets its anchor (I8): the view model does it.
                onSelect(cadence.id)
                dismiss()
            } label: {
                HStack {
                    Text(cadence.name)
                        .font(DS.Typography.settingsRowLabel)
                        .foregroundStyle(DS.Colors.primaryText)
                    Spacer()
                    if cadence.id == selectedId {
                        Image(systemName: "checkmark")
                            .foregroundStyle(DS.Colors.ink)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel(cadence.name)
            .accessibilityAddTraits(cadence.id == selectedId ? .isSelected : [])
            .accessibilityHint("Changes frequency to \(cadence.name)")
        }
        .navigationTitle("Change frequency")
        .navigationBarTitleDisplayMode(.inline)
        .tint(DS.Colors.ink)
    }
}
