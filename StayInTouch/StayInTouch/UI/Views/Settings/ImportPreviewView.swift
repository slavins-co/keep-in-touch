//
//  ImportPreviewView.swift
//  KeepInTouch
//
//  Created by Claude on 2/27/26.
//

import SwiftUI

struct ImportPreviewView: View {
    let preview: ImportPreview
    let onImport: (ImportPreview) -> Void
    let onCancel: () -> Void

    /// User's disambiguation choices: export person UUID → chosen tracked Person UUID
    @State private var disambiguationChoices: [UUID: UUID] = [:]

    private var allDisambiguated: Bool {
        preview.ambiguousPeople.allSatisfy { disambiguationChoices[$0.export.id] != nil }
    }

    private var resolvedPreview: ImportPreview {
        var resolved = preview
        for (exportPerson, _) in preview.ambiguousPeople {
            if let chosenId = disambiguationChoices[exportPerson.id] {
                resolved.remappedIds[exportPerson.id] = chosenId
            }
        }
        return resolved
    }

    var body: some View {
        NavigationStack {
            List {
                summarySection

                if !preview.newCadences.isEmpty {
                    Section("New frequencies") {
                        ForEach(preview.newCadences, id: \.id) { cadence in
                            LabeledContent {
                                Text(String.inflected("Every ^[\(cadence.frequencyDays) day](inflect: true)"))
                                    .foregroundStyle(DS.Colors.secondaryText)
                            } label: {
                                Text(verbatim: cadence.name)
                            }
                            .labeledContentStyle(SettingsValueStyle(minHeight: nil))
                        }
                    }
                }

                if !preview.newGroups.isEmpty {
                    Section("New groups") {
                        ForEach(preview.newGroups, id: \.id) { group in
                            GroupNameLabel(name: group.name, colorHex: group.colorHex)
                        }
                    }
                }

                if !preview.newPeople.isEmpty {
                    Section("New contacts") {
                        ForEach(preview.newPeople, id: \.id) { person in
                            Text(verbatim: person.displayName)
                        }
                    }
                }

                if !preview.updatedPeople.isEmpty {
                    Section("Matched contacts") {
                        ForEach(preview.updatedPeople, id: \.id) { person in
                            Text(verbatim: person.displayName)
                        }
                    }
                }

                if !preview.ambiguousPeople.isEmpty {
                    disambiguationSection
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Import preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import") { onImport(resolvedPreview) }
                        .bold()
                        .disabled(preview.isEmpty || !allDisambiguated)
                }
            }
        }
    }

    // MARK: - Summary

    /// Counts in `text` with outline symbols; brick only on the one line that
    /// needs attention, the skipped entries (P25).
    private var summarySection: some View {
        Section {
            ForEach(ImportPreviewSummary.lines(for: preview), id: \.text) { line in
                if line.needsAttention {
                    Label {
                        Text(line.text).foregroundStyle(DS.Colors.pastDue)
                    } icon: {
                        Image(systemName: line.systemImage).foregroundStyle(DS.Colors.pastDue)
                    }
                } else {
                    InfoLabel(verbatim: line.text, systemImage: line.systemImage)
                }
            }
        }
    }

    // MARK: - Disambiguation Helpers

    private var disambiguationSection: some View {
        let items = preview.ambiguousPeople.map {
            AmbiguousItem(exportPerson: $0.export, candidates: $0.candidates)
        }
        return Section("Select matching contact") {
            Text("These contacts match more than one person you track. Choose which one each updates.")
                .font(DS.Typography.caption)
                .foregroundStyle(DS.Colors.secondaryText)

            ForEach(items) { item in
                disambiguationRow(item: item)
            }
        }
    }

    private func disambiguationRow(item: AmbiguousItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(item.exportPerson.displayName)
                .font(DS.Typography.contactName)

            Menu {
                ForEach(item.candidates, id: \.id) { candidate in
                    Button(candidateLabel(candidate)) {
                        disambiguationChoices[item.exportPerson.id] = candidate.id
                    }
                }
            } label: {
                HStack {
                    if let chosenId = disambiguationChoices[item.exportPerson.id],
                       let chosen = item.candidates.first(where: { $0.id == chosenId }) {
                        Text(candidateLabel(chosen))
                            .foregroundStyle(DS.Colors.primaryText)
                    } else {
                        Text("Choose a contact")
                            .foregroundStyle(DS.Colors.secondaryText)
                    }
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption)
                        .foregroundStyle(DS.Colors.secondaryText)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func candidateLabel(_ person: Person) -> String {
        var parts = [person.displayName]
        if let method = person.lastTouchMethod {
            parts.append("Last: \(method.displayName)")
        }
        return parts.joined(separator: ", ")
    }
}

private struct AmbiguousItem: Identifiable {
    let exportPerson: ExportPerson
    let candidates: [Person]
    var id: UUID { exportPerson.id }
}

/// The Import preview's summary lines, kept out of the view so the copy is
/// testable.
enum ImportPreviewSummary {
    struct Line: Equatable {
        let text: String
        let systemImage: String
        var needsAttention = false
    }

    static func lines(for preview: ImportPreview) -> [Line] {
        var lines: [Line] = []
        let added = preview.newPeople.count
        let updated = preview.updatedPeople.count
        let ambiguous = preview.ambiguousPeople.count
        let cadences = preview.newCadences.count
        let groups = preview.newGroups.count
        if added > 0 {
            lines.append(Line(text: String.inflected("^[\(added) new contact](inflect: true) will be added"), systemImage: "person.badge.plus"))
        }
        if updated > 0 {
            lines.append(Line(text: String.inflected("^[\(updated) existing contact](inflect: true) will be updated"), systemImage: "arrow.triangle.2.circlepath"))
        }
        if ambiguous > 0 {
            let verb = ambiguous == 1 ? "needs" : "need"
            lines.append(Line(text: String.inflected("^[\(ambiguous) contact](inflect: true) \(verb) your choice"), systemImage: "questionmark.circle"))
        }
        if cadences > 0 {
            lines.append(Line(text: String.inflected("^[\(cadences) new frequency](inflect: true) will be created"), systemImage: SettingsSymbol.frequencies))
        }
        if groups > 0 {
            lines.append(Line(text: String.inflected("^[\(groups) new group](inflect: true) will be created"), systemImage: SettingsSymbol.groups))
        }
        let changedCadences = preview.updatedCadences.count
        let changedGroups = preview.updatedGroups.count
        if changedCadences > 0 {
            lines.append(Line(text: String.inflected("^[\(changedCadences) frequency](inflect: true) will be updated"), systemImage: SettingsSymbol.frequencies))
        }
        if changedGroups > 0 {
            lines.append(Line(text: String.inflected("^[\(changedGroups) group](inflect: true) will be updated"), systemImage: SettingsSymbol.groups))
        }
        let total = preview.touchEventCount
        let fresh = preview.newTouchEventCount
        if total > 0 {
            let text: String
            if fresh == total {
                text = String.inflected("^[\(total) connection](inflect: true) will be imported")
            } else if fresh > 0 {
                text = String.inflected("^[\(fresh) new connection](inflect: true) will be imported (\(total - fresh) already here)")
            } else {
                text = "Every connection is already here"
            }
            lines.append(Line(text: text, systemImage: "bubble.left.and.bubble.right"))
        }
        if preview.skippedCount > 0 {
            lines.append(Line(
                text: String.inflected("^[\(preview.skippedCount) invalid entry](inflect: true) will be skipped"),
                systemImage: Symbols.warning,
                needsAttention: true
            ))
        }
        if preview.isEmpty {
            lines.append(Line(text: "Nothing to import", systemImage: "info.circle"))
        }
        return lines
    }
}
