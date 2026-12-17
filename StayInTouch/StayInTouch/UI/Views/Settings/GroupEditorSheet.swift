//
//  GroupEditorSheet.swift
//  KeepInTouch
//
//  Created by Codex on 2/3/26.
//

import SwiftUI

struct GroupEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let group: Group?
    let existingNames: [String]
    let onSave: (Group) -> Void
    let onCancel: () -> Void
    let defaultSortOrder: Int
    /// Pushed inside the Contact Settings sheet (P20): no stack of its own,
    /// and Back stands in for Cancel.
    let isPushed: Bool

    @State private var name: String
    @State private var color: Color
    /// How the form opened (P16).
    private let startingName: String
    private let startingColor: Color

    init(
        group: Group?,
        existingNames: [String],
        defaultSortOrder: Int,
        isPushed: Bool = false,
        onSave: @escaping (Group) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.group = group
        self.isPushed = isPushed
        self.existingNames = existingNames
        self.defaultSortOrder = defaultSortOrder
        self.onSave = onSave
        self.onCancel = onCancel
        _name = State(initialValue: group?.name ?? "")
        let start = Self.startingColor(for: group)
        _color = State(initialValue: start)
        startingName = group?.name ?? ""
        startingColor = start
    }

    static func startingColor(for group: Group?) -> Color {
        group.map { Color(hex: $0.colorHex) } ?? .blue
    }

    /// A changed name or color (P16). Both colors resolve to hex at the same
    /// moment, so the new-group `.blue` (dynamic) compares equal in either
    /// appearance.
    static func isDirty(name: String, color: Color, startingName: String, startingColor: Color) -> Bool {
        GroupDraft(name: name, colorHex: color.toHex())
            != GroupDraft(name: startingName, colorHex: startingColor.toHex())
    }

    private var isDirty: Bool {
        Self.isDirty(name: name, color: color, startingName: startingName, startingColor: startingColor)
    }

    var body: some View {
        if isPushed {
            form
        } else {
            NavigationStack {
                form
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            DiscardGuardedCancelButton(isDirty: isDirty) {
                                onCancel()
                                dismiss()
                            }
                        }
                    }
            }
        }
    }

    private var form: some View {
        Form {
            Section("Group name") {
                TextField("Colleague", text: $name)
            }

            Section("Color") {
                ColorPicker("Group color", selection: $color, supportsOpacity: false)
                    .labelsHidden()
            }
        }
        // Pushed, this holds the Contact Settings sheet in place too.
        .interactiveDismissDisabled(isDirty)
        .discardGuardedBack(isPushed: isPushed, isDirty: isDirty) {
            onCancel()
            dismiss()
        }
        .navigationTitle(group == nil ? "New group" : "Edit group")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Save") { handleSave() }
                    .disabled(!isValid)
            }
        }
    }

    private var isValid: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 50 else { return false }
        if let group {
            if trimmed.caseInsensitiveCompare(group.name) != .orderedSame {
                if existingNames.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                    return false
                }
            }
        } else if existingNames.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return false
        }
        return true
    }

    private func handleSave() {
        let now = Date()
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let saved = Group(
            id: group?.id ?? UUID(),
            name: trimmed,
            colorHex: color.toHex(),
            sortOrder: group?.sortOrder ?? defaultSortOrder,
            createdAt: group?.createdAt ?? now,
            modifiedAt: now
        )
        onSave(saved)
        dismiss()
    }
}
