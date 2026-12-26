//
//  DataSettingsView.swift
//  KeepInTouch
//
//  Data export/import and the analytics switch, extracted from SettingsView.
//

import SwiftUI
import UniformTypeIdentifiers

struct DataSettingsView: View {
    @ObservedObject var viewModel: SettingsViewModel
    @EnvironmentObject private var purchaseManager: PurchaseManager

    @State private var paywallTrigger: PaywallTrigger?
    @State private var shareItem: ShareItem?
    @State private var showFilePicker = false
    @State private var importPreview: ImportPreview?
    @State private var pendingImport: ImportPreview?
    @State private var showImportErrorAlert = false
    @State private var importResultMessage = ""
    /// Bumped when a file import finishes, for the success haptic (P39).
    @State private var importSuccessCount = 0
    @State private var showExportFormatPicker = false
    @State private var showEraseConfirmation = false
    @State private var eraseConfirmationText = ""
    @State private var showPostImportMatch = false
    @State private var postImportResult: ImportResult?
    @State private var postImportMatchSummary: ContactMatchSummary?

    var body: some View {
        List {
            exportImportSection
            privacySection
            eraseSection
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Data & privacy")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $shareItem) { item in
            ShareSheet(items: item.urls) {
                for url in item.urls {
                    try? FileManager.default.removeItem(at: url)
                }
            }
        }
        .fileImporter(isPresented: $showFilePicker, allowedContentTypes: [UTType.json]) { result in
            switch result {
            case .success(let url):
                Task {
                    if let preview = await viewModel.parseImportFile(url: url) {
                        importPreview = preview
                    } else {
                        importResultMessage = "Could not read the file. Make sure it is a valid Keep In Touch export."
                        showImportErrorAlert = true
                    }
                }
            case .failure:
                importResultMessage = "Could not open the file."
                showImportErrorAlert = true
            }
        }
        // The import starts once the preview has closed: the failure alert is
        // dropped if it opens before that (tasks/lessons.md).
        .sheet(item: $importPreview, onDismiss: {
            guard let preview = pendingImport else { return }
            pendingImport = nil
            runImport(preview)
        }) { preview in
            ImportPreviewView(
                preview: preview,
                onImport: { resolvedPreview in
                    pendingImport = resolvedPreview
                    importPreview = nil
                },
                onCancel: {
                    importPreview = nil
                }
            )
        }
        .sheet(isPresented: $showPostImportMatch) {
            if let result = postImportResult, let matchSummary = postImportMatchSummary {
                PostImportMatchView(
                    importResult: result,
                    matchSummary: matchSummary,
                    viewModel: viewModel,
                    onDismiss: { showPostImportMatch = false }
                )
            }
        }
        .sensoryFeedback(.error, trigger: showImportErrorAlert) { _, failed in failed }
        .sensoryFeedback(.success, trigger: importSuccessCount)
        .alert("Import failed", isPresented: $showImportErrorAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importResultMessage)
        }
        // An alert, not the usual dialog: only an alert takes a text field. On
        // the screen, not the row, which can scroll away and close it.
        .alert(SettingsEraseRow.confirmTitle, isPresented: $showEraseConfirmation) {
            TextField(SettingsEraseRow.confirmWord, text: $eraseConfirmationText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button(SettingsEraseRow.confirmAction, role: .destructive) {
                guard SettingsEraseRow.isConfirmed(eraseConfirmationText) else { return }
                Haptics.medium()
                Task { await viewModel.eraseAllData() }
            }
            .disabled(!SettingsEraseRow.isConfirmed(eraseConfirmationText))
            // The backup, the format that can be imported again. Not the
            // format choice: a dialog can't open while an alert closes.
            Button(SettingsEraseRow.exportAction) { export(.json) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(SettingsEraseRow.confirmMessage(isPro: purchaseManager.isPro))
        }
        .sheet(item: $paywallTrigger) { trigger in
            PaywallView(source: trigger.source)
                .environmentObject(purchaseManager)
        }
    }

    // MARK: - Export & Import

    private var exportImportSection: some View {
        Section {
            Button {
                showExportFormatPicker = true
            } label: {
                Label("Export contacts", systemImage: "square.and.arrow.up")
            }
            .confirmationDialog("Export format", isPresented: $showExportFormatPicker) {
                ForEach(ExportFormat.allCases, id: \.self) { format in
                    Button(format.displayName) { export(format) }
                }
            } message: {
                Text("Choose a format for your export.")
            }

            Button {
                if purchaseManager.isPro {
                    showFilePicker = true
                } else {
                    AnalyticsService.track("pro.gate_tapped", parameters: ["source": "import"])
                    paywallTrigger = PaywallTrigger(source: "import")
                }
            } label: {
                Label("Import contacts", systemImage: "square.and.arrow.down")
            }

            if viewModel.isImporting {
                HStack(spacing: DS.Spacing.md) {
                    ProgressView()
                    Text("Importing...")
                        .font(DS.Typography.metadata)
                        .foregroundStyle(DS.Colors.secondaryText)
                }
            }
        } header: {
            Text("Export and import")
        } footer: {
            // Was a "backed up" tile and a seven-line footnote (P25).
            Text("Backed up with your device. Exports save to Files.")
                .foregroundStyle(DS.Colors.secondaryText)
        }
    }

    private func runImport(_ preview: ImportPreview) {
        Task {
            let (result, matchSummary) = await viewModel.performFileImport(preview)
            guard !result.saveFailed else {
                importResultMessage = "Couldn't save everything in the file. Keep it, free up some storage and import it again."
                showImportErrorAlert = true
                return
            }
            if result.importedAnything { importSuccessCount += 1 }

            if let matchSummary {
                postImportResult = result
                postImportMatchSummary = matchSummary
                showPostImportMatch = true
            } else {
                var parts: [String] = []
                if result.totalPeople > 0 {
                    parts.append("\(result.totalPeople) contact\(result.totalPeople == 1 ? "" : "s")")
                }
                if result.cadencesCreated > 0 {
                    parts.append("\(result.cadencesCreated) frequenc\(result.cadencesCreated == 1 ? "y" : "ies")")
                }
                if result.groupsCreated > 0 {
                    parts.append("\(result.groupsCreated) group\(result.groupsCreated == 1 ? "" : "s")")
                }
                importResultMessage = parts.isEmpty
                    ? "Nothing was imported."
                    : "Imported \(parts.joined(separator: ", ")) successfully."
                // A success with nothing to choose: a toast, not an alert (P8).
                ToastCenter.shared.show(importResultMessage)
            }
        }
    }

    private func export(_ format: ExportFormat) {
        let urls = viewModel.exportContacts(format: format)
        if !urls.isEmpty {
            shareItem = ShareItem(urls: urls)
        }
    }

    // MARK: - Privacy

    private var privacySection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { viewModel.settings.analyticsEnabled },
                set: { viewModel.setAnalyticsEnabled($0) }
            )) {
                InfoLabel("Anonymous usage analytics", systemImage: Symbols.stats)
            }
        } header: {
            Text("Privacy")
        } footer: {
            Text("Analytics never include names.")
                .foregroundStyle(DS.Colors.secondaryText)
        }
    }

    // MARK: - Erase

    private var eraseSection: some View {
        Section {
            Button(role: .destructive) {
                eraseConfirmationText = ""
                showEraseConfirmation = true
            } label: {
                // The destructive role colors the title only; a list tints the icon.
                Label {
                    Text(SettingsEraseRow.title)
                } icon: {
                    Image(systemName: SettingsSymbol.eraseAllData).foregroundStyle(.red)
                }
            }
            .disabled(!viewModel.canEraseAllData)
        } footer: {
            Text(SettingsEraseRow.footer)
                .foregroundStyle(DS.Colors.secondaryText)
        }
    }
}

private struct ShareItem: Identifiable {
    let id = UUID()
    let urls: [URL]
}
