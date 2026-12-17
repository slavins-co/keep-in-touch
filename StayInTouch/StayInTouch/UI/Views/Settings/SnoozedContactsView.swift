//
//  SnoozedContactsView.swift
//  KeepInTouch
//
//  Central list of actively-snoozed contacts with bulk un-snooze (#334).
//  Mirrors PausedContactsView; un-snooze is a one-tap clear (no date prompt).
//

import SwiftUI

struct SnoozedContactsView: View {
    @StateObject private var viewModel = SnoozedContactsViewModel()
    @State private var selection: Set<UUID> = []
    @Environment(\.editMode) private var editMode

    @State private var unsnoozeTargets: [Person] = []
    @State private var showUnsnoozeConfirm = false

    var body: some View {
        List(selection: $selection) {
            ForEach(viewModel.people, id: \.id) { person in
                NavigationLink {
                    PersonDetailView(person: person)
                } label: {
                    ManageStampRow(
                        person: person,
                        detail: person.snoozedUntil.map { ManageListText.snoozedUntil($0) }
                    )
                }
                .tag(person.id)
            }
        }
        .overlay {
            if viewModel.people.isEmpty {
                ContentUnavailableView {
                    Label("No one is snoozed.", systemImage: SettingsSymbol.snoozed)
                } description: {
                    Text("Snoozed people get no reminders until their snooze ends.")
                        .foregroundStyle(DS.Colors.secondaryText)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DS.Colors.groupedBackground)
            }
        }
        .navigationTitle("Snoozed")
        .navigationBarTitleDisplayMode(.inline)
        // Hide the tab bar on this pushed sub-screen so the bottom-bar bulk
        // actions aren't obscured by the floating tab bar (iOS 26).
        .toolbarVisibility(.hidden, for: .tabBar)
        .toolbar {
            // Edit and the bulk bar do nothing on an empty list, so they hide (P28).
            if !viewModel.people.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                }
                ToolbarItem(placement: .bottomBar) {
                    Button("Remove all snoozes") {
                        unsnoozeTargets = viewModel.people
                        showUnsnoozeConfirm = true
                    }
                }
                ToolbarItem(placement: .bottomBar) {
                    Button("Remove selected") {
                        unsnoozeTargets = viewModel.people.filter { selection.contains($0.id) }
                        showUnsnoozeConfirm = true
                    }
                    .disabled(selection.isEmpty)
                }
            }
        }
        .alert("Remove these snoozes?", isPresented: $showUnsnoozeConfirm) {
            Button("Remove snoozes") {
                viewModel.unsnooze(unsnoozeTargets)
                cleanupAfterUnsnooze()
            }
            Button("Cancel", role: .cancel) {
                unsnoozeTargets = []
            }
        } message: {
            Text("They'll resume their normal reminder schedule.")
        }
        .onAppear { viewModel.load() }
        // Undo of a removal lands after the detail has already popped.
        .onReceive(NotificationCenter.default.publisher(for: .personDidChange)) { _ in viewModel.load() }
    }

    private func cleanupAfterUnsnooze() {
        showUnsnoozeConfirm = false
        selection.removeAll()
        // Edit hides on an empty list, so leave it off rather than stuck on.
        editMode?.wrappedValue = .inactive
        unsnoozeTargets = []
        viewModel.load()
    }
}
