//
//  ManageCadencesView.swift
//  KeepInTouch
//
//  Created by Codex on 2/3/26.
//

import SwiftUI

struct ManageCadencesView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var purchaseManager: PurchaseManager
    @StateObject private var viewModel = ManageCadencesViewModel()

    @State private var showNewCadence = false
    @State private var editingCadence: Cadence?
    @State private var deleteTarget: Cadence?
    @State private var paywallTrigger: PaywallTrigger?

    var body: some View {
        List {
            ForEach(viewModel.cadences, id: \.id) { cadence in
                NavigationLink {
                    CadenceContactsView(cadence: cadence)
                } label: {
                    // The name, then "Every 7 days, 2 people"; "Default" trails
                    // only on the frequency the app uses (P28, B4). At
                    // accessibility sizes it drops under the name.
                    LabeledContent {
                        if viewModel.showsDefaultBadge(for: cadence) {
                            Text("Default")
                                .font(DS.Typography.metadata)
                                .foregroundStyle(DS.Colors.secondaryText)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                            Text(verbatim: cadence.name)
                                .foregroundStyle(DS.Colors.primaryText)
                            Text(viewModel.summary(for: cadence))
                                .font(DS.Typography.metadata)
                                .foregroundStyle(DS.Colors.secondaryText)
                        }
                    }
                    .labeledContentStyle(SettingsValueStyle(minHeight: nil))
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        guard viewModel.canDelete(cadence) else { return }
                        deleteTarget = cadence
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .disabled(!viewModel.canDelete(cadence))
                }
                .swipeActions(edge: .trailing) {
                    Button {
                        editingCadence = cadence
                    } label: {
                        Label("Edit", systemImage: "pencil")
                    }
                    .tint(DS.Colors.accent)
                }
                // On the row, so the dialog rises from the frequency being deleted (P8).
                .confirmationDialog(
                    "Delete this frequency?",
                    isPresented: deleteBinding(for: cadence),
                    titleVisibility: .visible
                ) {
                    Button("Delete frequency", role: .destructive) {
                        Haptics.medium()
                        // Moves its people to the default first (I9).
                        viewModel.delete(cadence: cadence)
                        deleteTarget = nil
                    }
                    Button("Cancel", role: .cancel) { deleteTarget = nil }
                } message: {
                    Text(deleteMessage(for: cadence))
                }
            }
        }
        .navigationTitle("Frequencies")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Add frequency", systemImage: "plus") {
                    if purchaseManager.isPro {
                        showNewCadence = true
                    } else {
                        AnalyticsService.track("pro.gate_tapped", parameters: ["source": "custom_cadence"])
                        paywallTrigger = PaywallTrigger(source: "custom_cadence")
                    }
                }
            }
        }
        .sheet(item: $editingCadence) { cadence in
            CadenceEditorSheet(
                cadence: cadence,
                isEffectiveDefault: viewModel.showsDefaultBadge(for: cadence),
                existingNames: viewModel.cadences.map { $0.name },
                defaultSortOrder: viewModel.cadences.count,
                onSave: { cadence, makeDefault in
                    viewModel.save(cadence, makeDefault: makeDefault)
                },
                onCancel: {}
            )
        }
        .sheet(isPresented: $showNewCadence) {
            CadenceEditorSheet(
                cadence: nil,
                existingNames: viewModel.cadences.map { $0.name },
                defaultSortOrder: viewModel.cadences.count,
                onSave: { cadence, makeDefault in
                    viewModel.save(cadence, makeDefault: makeDefault)
                    showNewCadence = false
                },
                onCancel: { showNewCadence = false }
            )
        }
        .sheet(item: $paywallTrigger) { trigger in
            PaywallView(source: trigger.source).environmentObject(purchaseManager)
        }
        .onAppear { viewModel.load() }
    }

    private func deleteBinding(for cadence: Cadence) -> Binding<Bool> {
        Binding(
            get: { deleteTarget?.id == cadence.id },
            set: { if !$0, deleteTarget?.id == cadence.id { deleteTarget = nil } }
        )
    }

    private func deleteMessage(for cadence: Cadence) -> String {
        let count = viewModel.countsByCadence[cadence.id, default: 0]
        return count > 0
            ? String.inflected("^[\(count) person](inflect: true) will move to the default frequency. This can't be undone.")
            : "This can't be undone."
    }
}
