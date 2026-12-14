//
//  OnboardingFlowView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

/// Onboarding as a native `NavigationStack`: system back button and
/// swipe-back, with a thin progress view in the principal toolbar slot.
/// When contacts are imported the view model makes notifications the new
/// root; the stack is rebuilt (cross-fade) so back cannot reach the
/// pre-import steps.
struct OnboardingFlowView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        ZStack {
            NavigationStack(path: pathBinding) {
                screen(for: viewModel.rootStep)
                    .navigationDestination(for: OnboardingViewModel.Step.self) { step in
                        screen(for: step)
                    }
            }
            .id(viewModel.rootStep)
            .transition(.opacity)
        }
        .motion(value: viewModel.rootStep)
    }

    private var pathBinding: Binding<[OnboardingViewModel.Step]> {
        Binding(
            get: { viewModel.path },
            set: { viewModel.updatePath($0) }
        )
    }

    private func screen(for step: OnboardingViewModel.Step) -> some View {
        stepContent(for: step)
            .modifier(OnboardingStepChrome(viewModel: viewModel, step: step))
    }

    @ViewBuilder
    private func stepContent(for step: OnboardingViewModel.Step) -> some View {
        switch step {
        case .welcome:
            WelcomeView(viewModel: viewModel)
        case .contactsPermission:
            ContactsPermissionView(viewModel: viewModel)
        case .contactsRequired:
            ContactsRequiredView(viewModel: viewModel)
        case .contactPicker:
            ContactPickerView(viewModel: viewModel)
        case .groupAssignment:
            CadenceAssignmentView(viewModel: viewModel)
        case .lastTouchSeeding:
            LastTouchSeedingView(viewModel: viewModel)
        case .notificationsPermission:
            NotificationsPermissionView(viewModel: viewModel)
        }
    }
}

/// Shared navigation chrome for every onboarding step.
private struct OnboardingStepChrome: ViewModifier {
    @ObservedObject var viewModel: OnboardingViewModel
    let step: OnboardingViewModel.Step

    func body(content: Content) -> some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            // Hiding the back button also disables swipe-back.
            .navigationBarBackButtonHidden(viewModel.isImporting || viewModel.isCompleting)
            // `toolbarVisibility` is iOS 18+; the app targets iOS 17.
            .toolbar(step == .welcome ? .hidden : .automatic, for: .navigationBar)
            .toolbar {
                if step != .welcome {
                    ToolbarItem(placement: .principal) {
                        OnboardingProgressView(fraction: viewModel.progressFraction)
                    }
                }
            }
    }
}

private struct OnboardingProgressView: View {
    let fraction: Double

    var body: some View {
        ProgressView(value: fraction)
            .frame(width: 140)
            .motion(value: fraction)
            .accessibilityLabel("Setup progress")
    }
}

#Preview {
    OnboardingFlowView(viewModel: OnboardingViewModel())
}
