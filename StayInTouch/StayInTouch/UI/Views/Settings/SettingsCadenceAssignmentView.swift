//
//  SettingsCadenceAssignmentView.swift
//  KeepInTouch
//
//  Created by Codex on 2/15/26.
//

import SwiftUI

struct SettingsCadenceAssignmentView: View {
    let contacts: [ContactSummary]
    let cadences: [Cadence]
    let onImport: ([String: UUID]) -> Void
    let onCancel: () -> Void

    @State private var assignments: [String: UUID] = [:]

    var body: some View {
        NavigationStack {
            VStack(spacing: DS.Spacing.md) {
                Text("Pick how often you want to keep in touch with each person.")
                    .font(DS.Typography.metadata)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                    .padding(.top, DS.Spacing.sm)

                List(contacts) { contact in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(contact.displayName)
                            .font(DS.Typography.contactName)

                        Picker("Frequency", selection: binding(for: contact.identifier)) {
                            ForEach(cadences, id: \.id) { cadence in
                                Text(cadence.name).tag(cadence.id)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                    .padding(.vertical, DS.Spacing.sm)
                }
                .listStyle(.plain)
            }
            .navigationTitle("Assign frequencies")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    DiscardGuardedCancelButton(isDirty: true, onCancel: onCancel)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Import") { onImport(assignments) }
                }
            }
            .onAppear {
                let defaultId = cadences.first(where: { $0.isDefault })?.id ?? cadences.first?.id ?? UUID()
                for contact in contacts where assignments[contact.identifier] == nil {
                    assignments[contact.identifier] = defaultId
                }
            }
        }
        // The people picked in the step before are always at stake (P16).
        .interactiveDismissDisabled()
    }

    private func binding(for contactId: String) -> Binding<UUID> {
        let fallback = cadences.first(where: { $0.isDefault })?.id ?? cadences.first?.id ?? UUID()
        return Binding<UUID>(
            get: { assignments[contactId] ?? fallback },
            set: { assignments[contactId] = $0 }
        )
    }
}
