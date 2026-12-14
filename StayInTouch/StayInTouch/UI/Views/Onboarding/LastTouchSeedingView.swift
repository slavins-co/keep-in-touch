//
//  LastTouchSeedingView.swift
//  KeepInTouch
//

import SwiftUI

/// Onboarding step: roughly when the user last connected with each picked
/// person, so the first due dates are honest. Everyone starts on
/// "Can't remember".
struct LastTouchSeedingView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingChoiceList(
            question: "When did you last connect?",
            people: viewModel.selectedContactsInPickerOrder,
            options: LastTouchOption.allCases,
            title: \.rawValue,
            selection: binding,
            sharedValue: viewModel.sharedLastTouch,
            applyToAll: viewModel.applyLastTouchToAll,
            isContinueDisabled: viewModel.isImporting,
            onContinue: viewModel.continueFromLastTouchSeeding
        )
    }

    private func binding(for contact: ContactSummary) -> Binding<LastTouchOption> {
        Binding(
            get: { viewModel.contactLastTouchSelections[contact.identifier] ?? .cantRemember },
            set: { viewModel.contactLastTouchSelections[contact.identifier] = $0 }
        )
    }
}
