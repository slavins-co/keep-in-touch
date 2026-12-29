//
//  PostImportMatchView.swift
//  KeepInTouch
//
//  Created by Claude on 3/2/26.
//

import SwiftUI

struct PostImportMatchView: View {
    let importResult: ImportResult
    let initialMatchSummary: ContactMatchSummary
    @ObservedObject var viewModel: SettingsViewModel
    let onDismiss: () -> Void

    @State private var linkedNames: [String]
    @State private var unmatchedPeople: [(id: UUID, displayName: String)]
    @State private var linkingPersonId: UUID?
    /// Why the last Link didn't work, shown in that person's row (#572).
    @State private var linkFailure: (personId: UUID, reason: String)?

    init(importResult: ImportResult, matchSummary: ContactMatchSummary, viewModel: SettingsViewModel, onDismiss: @escaping () -> Void) {
        self.importResult = importResult
        self.initialMatchSummary = matchSummary
        self.viewModel = viewModel
        self.onDismiss = onDismiss
        _linkedNames = State(initialValue: matchSummary.matchedNames)
        _unmatchedPeople = State(initialValue: matchSummary.unmatchedPeople)
    }

    var body: some View {
        NavigationStack {
            List {
                summarySection
                importSummarySection

                if !linkedNames.isEmpty {
                    Section("Linked to Contacts (\(linkedNames.count))") {
                        ForEach(linkedNames, id: \.self) { name in
                            InfoLabel(verbatim: name, systemImage: Symbols.done)
                        }
                    }
                }

                if !unmatchedPeople.isEmpty {
                    Section("Not linked (\(unmatchedPeople.count))") {
                        ForEach(unmatchedPeople, id: \.id) { person in
                            HStack {
                                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                                    Text(verbatim: person.displayName)
                                    if let linkFailure, linkFailure.personId == person.id {
                                        Text(verbatim: linkFailure.reason)
                                            .font(DS.Typography.meta)
                                            .foregroundStyle(DS.Colors.secondaryText)
                                    }
                                }
                                Spacer()
                                Button("Link") {
                                    linkingPersonId = person.id
                                    ContactPickerPresenter.present { cnIdentifier in
                                        if let personId = linkingPersonId {
                                            linkFailure = viewModel
                                                .linkContactManually(personId: personId, cnIdentifier: cnIdentifier)
                                                .map { (personId, $0) }
                                            if let reason = linkFailure?.reason {
                                                AccessibilityAnnouncer.post(reason)
                                            } else if let index = unmatchedPeople.firstIndex(where: { $0.id == personId }) {
                                                let name = unmatchedPeople[index].displayName
                                                unmatchedPeople.remove(at: index)
                                                linkedNames.append(name)
                                            }
                                        }
                                        linkingPersonId = nil
                                    }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .accessibilityLabel("Link \(person.displayName)")
                                .accessibilityHint("Opens Contacts to choose a match")
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Import complete")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: onDismiss)
                        .bold()
                }
            }
        }
    }

    private var summarySection: some View {
        Section {
            if linkedNames.isEmpty && unmatchedPeople.isEmpty {
                InfoLabel("No one to link to Contacts", systemImage: "info.circle")
            } else {
                let total = linkedNames.count + unmatchedPeople.count
                InfoLabel(verbatim: String.inflected("\(linkedNames.count) of ^[\(total) contact](inflect: true) linked to Contacts"), systemImage: "person.crop.circle.badge.checkmark")
            }
        }
    }

    private var importSummarySection: some View {
        Section("Imported") {
            if importResult.totalPeople > 0 {
                InfoLabel(verbatim: String.inflected("^[\(importResult.totalPeople) contact](inflect: true)"), systemImage: "person")
            }
            if importResult.cadencesCreated > 0 {
                InfoLabel(verbatim: String.inflected("^[\(importResult.cadencesCreated) frequency](inflect: true)"), systemImage: SettingsSymbol.frequencies)
            }
            if importResult.groupsCreated > 0 {
                InfoLabel(verbatim: String.inflected("^[\(importResult.groupsCreated) group](inflect: true)"), systemImage: SettingsSymbol.groups)
            }
        }
    }
}
