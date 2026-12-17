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
                    // The name is the row's title, the count trails (P28).
                    LabeledContent {
                        Text(viewModel.peopleCountText(for: group))
                            .foregroundStyle(DS.Colors.secondaryText)
                    } label: {
                        GroupNameLabel(name: group.name, colorHex: group.colorHex)
                    }
                    .labeledContentStyle(SettingsValueStyle(minHeight: nil))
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
        .overlay {
            if viewModel.groups.isEmpty {
                ContentUnavailableView {
                    Label("No groups yet.", systemImage: SettingsSymbol.groups)
                } description: {
                    Text("Groups let you filter Home, like Family or Work.")
                        .foregroundStyle(DS.Colors.secondaryText)
                } actions: {
                    Button("New group") { showNewGroup = true }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DS.Colors.groupedBackground)
            }
        }
        .navigationTitle("Groups")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Add group", systemImage: "plus") {
                    showNewGroup = true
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
            ? String.inflected("^[\(count) person](inflect: true) will lose this group. This can't be undone.")
            : "This can't be undone."
    }
}
