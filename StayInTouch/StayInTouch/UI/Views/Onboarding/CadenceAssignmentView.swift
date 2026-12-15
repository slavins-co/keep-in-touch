//
//  CadenceAssignmentView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

/// Onboarding step: how often to keep in touch with each picked person.
/// Everyone starts on the default (Monthly).
struct CadenceAssignmentView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingChoiceList(
            question: "How often do you want to keep in touch?",
            people: viewModel.selectedContactsInPickerOrder,
            options: viewModel.cadences.map(\.id),
            title: cadenceName,
            selection: binding,
            sharedValue: viewModel.sharedCadenceId,
            applyToAll: viewModel.applyCadenceToAll,
            onContinue: viewModel.continueFromGroupAssignment
        )
    }

    private func cadenceName(_ id: UUID) -> String {
        viewModel.cadences.first { $0.id == id }?.name ?? ""
    }

    private func binding(for contact: ContactSummary) -> Binding<UUID> {
        let fallback = viewModel.selectedCadenceId ?? viewModel.cadences.first?.id ?? UUID()
        return Binding(
            get: { viewModel.contactGroupSelections[contact.identifier] ?? fallback },
            set: { viewModel.contactGroupSelections[contact.identifier] = $0 }
        )
    }
}
