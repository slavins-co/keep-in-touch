//
//  PausedContactsView.swift
//  KeepInTouch
//
//  Created by Codex on 2/3/26.
//

import SwiftUI

struct PausedContactsView: View {
    @StateObject private var viewModel = PausedContactsViewModel()
    @State private var selection: Set<UUID> = []
    @Environment(\.editMode) private var editMode

    @State private var resumeTargets: [Person] = []
    @State private var showResumePrompt: Bool
    @State private var showDatePicker = false
    @State private var pickedDate = Date()

    /// `confirmingResume` opens with the resume dialog up (previews).
    init(confirmingResume: Bool = false) {
        _showResumePrompt = State(initialValue: confirmingResume)
    }

    var body: some View {
        List(selection: $selection) {
            ForEach(viewModel.people, id: \.id) { person in
                NavigationLink {
                    PersonDetailView(person: person)
                } label: {
                    // The title already says Paused, so the row doesn't (P28).
                    ManageStampRow(person: person)
                }
                .tag(person.id)
            }
        }
        .overlay {
            if viewModel.people.isEmpty {
                ContentUnavailableView {
                    Label("No one is paused.", systemImage: SettingsSymbol.paused)
                } description: {
                    Text("Paused people stay off Home until you resume them.")
                        .foregroundStyle(DS.Colors.secondaryText)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DS.Colors.groupedBackground)
            }
        }
        .navigationTitle("Paused")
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
                    Button("Resume all") {
                        resumeTargets = viewModel.people
                        showResumePrompt = true
                    }
                }
                ToolbarItem(placement: .bottomBar) {
                    Button("Resume selected") {
                        resumeTargets = viewModel.people.filter { selection.contains($0.id) }
                        showResumePrompt = true
                    }
                    .disabled(selection.isEmpty)
                }
            }
        }
        .confirmationDialog(ResumeChoice.promptTitle, isPresented: $showResumePrompt, titleVisibility: .visible) {
            ForEach(ResumeChoice.allCases) { choice in
                Button(choice.title) { resume(choice) }
            }
            Button("Cancel", role: .cancel) {
                resumeTargets = []
            }
        }
        .sheet(isPresented: $showDatePicker) {
            NavigationStack {
                DatePicker("Last connection", selection: $pickedDate, in: ...Date(), displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .padding()
                    .navigationTitle("Last connection")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Save") {
                                viewModel.resume(resumeTargets, lastTouchAt: pickedDate)
                                cleanupAfterResume()
                            }
                        }
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Cancel") { showDatePicker = false }
                        }
                    }
            }
        }
        .onAppear { viewModel.load() }
        // Undo of a removal lands after the detail has already popped.
        .onReceive(NotificationCenter.default.publisher(for: .personDidChange)) { _ in viewModel.load() }
    }

    private func resume(_ choice: ResumeChoice) {
        switch choice {
        case .today:
            viewModel.resume(resumeTargets, lastTouchAt: Date())
            cleanupAfterResume()
        case .pickDate:
            pickedDate = Date()
            showDatePicker = true
        case .skip:
            viewModel.resume(resumeTargets, lastTouchAt: nil)
            cleanupAfterResume()
        }
    }

    private func cleanupAfterResume() {
        showDatePicker = false
        showResumePrompt = false
        selection.removeAll()
        // Edit hides on an empty list, so leave it off rather than stuck on.
        editMode?.wrappedValue = .inactive
        resumeTargets = []
        viewModel.load()
    }
}
