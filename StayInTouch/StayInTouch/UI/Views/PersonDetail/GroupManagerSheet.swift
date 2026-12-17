//
//  GroupManagerSheet.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

/// Which groups this person is in. Pushed inside the Contact Settings sheet
/// (P20, `isPushed`), or a sheet of its own from the walkthrough's inline zone.
struct GroupManagerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let groups: [Group]
    let selectedIds: Set<UUID>
    var isPushed = false
    let onAdd: (Group) -> Void
    let onRemove: (Group) -> Void
    /// "New group" in the empty state; hidden when nil.
    var onNewGroup: (() -> Void)?

    var body: some View {
        if isPushed {
            content
        } else {
            NavigationStack {
                content
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { dismiss() }
                        }
                    }
            }
        }
    }

    private var content: some View {
        Form {
            if groups.isEmpty {
                Section {
                    Text("No groups yet.")
                        .font(DS.Typography.settingsRowLabel)
                        .foregroundStyle(DS.Colors.secondaryText)
                    if let onNewGroup {
                        Button(action: onNewGroup) {
                            Label("New group", systemImage: "plus")
                                .font(DS.Typography.settingsRowLabel)
                                .foregroundStyle(DS.Colors.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .accessibilityHint("Opens a new group")
                    }
                }
            } else {
                Section {
                    ForEach(groups) { group in
                        row(for: group)
                    }
                }
            }
        }
        .navigationTitle("Groups")
        .navigationBarTitleDisplayMode(.inline)
        .tint(DS.Colors.ink)
    }

    private func row(for group: Group) -> some View {
        let isSelected = selectedIds.contains(group.id)
        return Button {
            if isSelected {
                onRemove(group)
            } else {
                onAdd(group)
            }
        } label: {
            HStack(spacing: DS.Spacing.md) {
                GroupDot(colorHex: group.colorHex)
                Text(group.name)
                    .font(DS.Typography.settingsRowLabel)
                    .foregroundStyle(DS.Colors.primaryText)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(DS.Colors.ink)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel(group.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isSelected ? "Removes from \(group.name)" : "Adds to \(group.name)")
    }
}
