//
//  ManageGroupsView.swift
//  KeepInTouch
//
//  Created by Codex on 2/3/26.
//

import SwiftUI

struct ManageGroupsView: View {
    @StateObject private var viewModel = ManageGroupsViewModel()

    @State private var showNewGroup = false
    @State private var editingGroup: Group?
    @State private var deleteTarget: Group?

    var body: some View {
        List {
            ForEach(viewModel.groups, id: \.id) { group in
                NavigationLink {
                    GroupContactsView(group: group)
                } label: {
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        GroupPill(group: group)

                        Text(viewModel.contactCountText(for: group))
                            .font(DS.Typography.metadata)
                            .foregroundStyle(DS.Colors.secondaryText)
                    }
                    .padding(.vertical, DS.Spacing.xs)
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        deleteTarget = group
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button {
                        editingGroup = group
                    } label: {
                        Label("Edit", systemImage: "pencil")
                    }
                    .tint(DS.Colors.accent)
                }
                // On the row, so the dialog rises from the group being deleted (P8).
                .confirmationDialog(
                    "Delete this group?",
                    isPresented: deleteBinding(for: group),
                    titleVisibility: .visible
                ) {
                    Button("Delete group", role: .destructive) {
                        Haptics.medium()
                        viewModel.delete(group: group)
                        deleteTarget = nil
                    }
                    Button("Cancel", role: .cancel) { deleteTarget = nil }
                } message: {
                    Text(deleteMessage(for: group))
                }
            }
        }
        .navigationTitle("Manage Groups")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showNewGroup = true
                } label: {
                    Label("Add group", systemImage: "plus.circle.fill")
                }
            }
        }
        .sheet(item: $editingGroup) { group in
            GroupEditorSheet(
                group: group,
                existingNames: viewModel.groups.map { $0.name },
                defaultSortOrder: viewModel.groups.count,
                onSave: { group in
                    viewModel.save(group)
                },
                onCancel: {}
            )
        }
        .sheet(isPresented: $showNewGroup) {
            GroupEditorSheet(
                group: nil,
                existingNames: viewModel.groups.map { $0.name },
                defaultSortOrder: viewModel.groups.count,
                onSave: { group in
                    viewModel.save(group)
                    showNewGroup = false
                },
                onCancel: { showNewGroup = false }
            )
        }
        .onAppear { viewModel.load() }
    }

    private func deleteBinding(for group: Group) -> Binding<Bool> {
        Binding(
            get: { deleteTarget?.id == group.id },
            set: { if !$0, deleteTarget?.id == group.id { deleteTarget = nil } }
        )
    }

    private func deleteMessage(for group: Group) -> String {
        let count = viewModel.countsByGroup[group.id, default: 0]
        return count > 0
            ? "\(count) contacts will lose this group. This can't be undone."
            : "This can't be undone."
    }
}
