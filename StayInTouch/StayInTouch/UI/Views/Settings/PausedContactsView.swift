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
                    HStack {
                        Text(person.displayName)
                            .font(DS.Typography.contactName)
                        Spacer()
                        if person.isPaused {
                            Text("Paused")
                                .font(DS.Typography.caption)
                                .foregroundStyle(DS.Colors.secondaryText)
                        }
                    }
                }
                .tag(person.id)
            }
        }
        .navigationTitle("Paused contacts")
        // Hide the tab bar on this pushed sub-screen so the bottom-bar bulk
        // actions aren't obscured by the floating tab bar (iOS 26).
        .toolbarVisibility(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                EditButton()
            }
            ToolbarItem(placement: .bottomBar) {
                Button("Resume all") {
                    resumeTargets = viewModel.people
                    showResumePrompt = true
                }
                .disabled(viewModel.people.isEmpty)
            }
            ToolbarItem(placement: .bottomBar) {
                Button("Resume selected") {
                    resumeTargets = viewModel.people.filter { selection.contains($0.id) }
                    showResumePrompt = true
                }
                .disabled(selection.isEmpty)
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
        resumeTargets = []
        viewModel.load()
    }
}
