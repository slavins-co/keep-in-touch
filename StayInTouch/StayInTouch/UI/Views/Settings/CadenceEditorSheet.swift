//
//  CadenceEditorSheet.swift
//  KeepInTouch
//
//  Created by Codex on 2/3/26.
//

import SwiftUI

struct CadenceEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let cadence: Cadence?
    let existingNames: [String]
    let onSave: (Cadence, Bool) -> Void
    let onCancel: () -> Void
    let defaultSortOrder: Int

    @State private var name: String
    @State private var frequencyDays: Int
    @State private var warningDays: Int
    @State private var isDefault: Bool
    /// Already the default: no toggle, since turning it off had nothing to
    /// fall back to and did nothing on save (#468).
    private let isCurrentDefault: Bool
    /// How the form opened (P16).
    private let startingDraft: CadenceDraft

    /// `isEffectiveDefault` starts the "Set as default" toggle from the badge,
    /// not the raw flag, which every seeded frequency carries; otherwise saving
    /// any edit to one would make it the sole default.
    init(cadence: Cadence?, isEffectiveDefault: Bool? = nil, existingNames: [String], defaultSortOrder: Int, onSave: @escaping (Cadence, Bool) -> Void, onCancel: @escaping () -> Void) {
        self.cadence = cadence
        self.existingNames = existingNames
        self.defaultSortOrder = defaultSortOrder
        self.onSave = onSave
        self.onCancel = onCancel
        _name = State(initialValue: cadence?.name ?? "")
        _frequencyDays = State(initialValue: cadence?.frequencyDays ?? 30)
        _warningDays = State(initialValue: cadence?.warningDays ?? 3)
        _isDefault = State(initialValue: isEffectiveDefault ?? cadence?.isDefault ?? false)
        isCurrentDefault = cadence != nil && (isEffectiveDefault ?? false)
        startingDraft = Self.startingDraft(cadence: cadence, isEffectiveDefault: isEffectiveDefault)
    }

    static func startingDraft(cadence: Cadence?, isEffectiveDefault: Bool?) -> CadenceDraft {
        CadenceDraft(
            name: cadence?.name ?? "",
            frequencyDays: cadence?.frequencyDays ?? 30,
            warningDays: cadence?.warningDays ?? 3,
            isDefault: isEffectiveDefault ?? cadence?.isDefault ?? false
        )
    }

    /// Any field changed (P16).
    private var isDirty: Bool {
        CadenceDraft(name: name, frequencyDays: frequencyDays, warningDays: warningDays, isDefault: isDefault) != startingDraft
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Frequency name") {
                    TextField("Close Friends", text: $name)
                }

                Section("Days between check-ins") {
                    Stepper(value: $frequencyDays, in: 1...365) {
                        Text(String.inflected("^[\(frequencyDays) day](inflect: true)"))
                    }
                    // The warning has to be shorter, or Save is off (#594).
                    .onChange(of: frequencyDays) { _, days in
                        warningDays = min(warningDays, max(0, days - 1))
                    }
                }

                Section("Days of warning before due") {
                    Stepper(value: $warningDays, in: 0...max(0, frequencyDays - 1)) {
                        Text(String.inflected("^[\(warningDays) day](inflect: true)"))
                    }
                    Text("Show \"due soon\" before the interval expires")
                        .font(DS.Typography.metadata)
                        .foregroundStyle(DS.Colors.secondaryText)
                }

                Section {
                    if isCurrentDefault {
                        Text("Default frequency")
                            .foregroundStyle(DS.Colors.primaryText)
                    } else {
                        Toggle("Set as default", isOn: $isDefault)
                    }
                } footer: {
                    if isCurrentDefault {
                        Text("To change the default, set another frequency as default.")
                            .foregroundStyle(DS.Colors.secondaryText)
                    }
                }
            }
            .navigationTitle(cadence == nil ? "New frequency" : "Edit frequency")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    DiscardGuardedCancelButton(isDirty: isDirty) {
                        onCancel()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { handleSave() }
                        .disabled(!isValid)
                }
            }
        }
        .interactiveDismissDisabled(isDirty)
    }

    private var isValid: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 50 else { return false }
        if let cadence {
            if trimmed.caseInsensitiveCompare(cadence.name) != .orderedSame {
                if existingNames.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                    return false
                }
            }
        } else if existingNames.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return false
        }
        return frequencyDays >= 1 && frequencyDays <= 365 && warningDays < frequencyDays
    }

    private func handleSave() {
        let now = Date()
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let saved = Cadence(
            id: cadence?.id ?? UUID(),
            name: trimmed,
            frequencyDays: frequencyDays,
            warningDays: warningDays,
            colorHex: cadence?.colorHex,
            isDefault: cadence?.isDefault ?? false,
            sortOrder: cadence?.sortOrder ?? defaultSortOrder,
            createdAt: cadence?.createdAt ?? now,
            modifiedAt: now
        )
        onSave(saved, isDefault)
        dismiss()
    }
}
