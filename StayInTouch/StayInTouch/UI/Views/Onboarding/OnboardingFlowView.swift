//
//  OnboardingFlowView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

/// Onboarding as a native `NavigationStack`: system back button and
/// swipe-back. One progress bar sits over the stack, in the navigation bar's
/// middle, rather than in each page's toolbar, so a push slides the pages
/// under a single bar that fills in place (#448). When contacts are imported
/// the view model makes the next step the new root; the stack is rebuilt
/// (cross-fade) so back cannot reach the pre-import steps.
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
        .motion(Motion.fade, value: viewModel.rootStep, fadeWhenReduced: true)
        .overlay(alignment: .top) {
            OnboardingProgressView(fraction: viewModel.progressFraction)
                .frame(height: OnboardingProgressView.barRowHeight)
                .opacity(viewModel.showsProgress ? 1 : 0)
                .motion(Motion.quick, value: viewModel.showsProgress, fadeWhenReduced: true)
                .allowsHitTesting(false)
                .accessibilityHidden(!viewModel.showsProgress)
        }
        // Below the back button and progress row, clear of the step's button.
        .toastHost(.top(OnboardingProgressView.barRowHeight + DS.Spacing.sm))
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
        case .analyticsConsent:
            AnalyticsConsentView(viewModel: viewModel)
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
            .toolbarVisibility(step == .welcome ? .hidden : .automatic, for: .navigationBar)
            .toolbar {
                if step != .welcome {
                    // Holds the middle of the bar for the one progress view
                    // drawn over the stack, so no inline title shows under it.
                    ToolbarItem(placement: .principal) {
                        Color.clear
                            .frame(width: OnboardingProgressView.barWidth, height: 1)
                            .accessibilityHidden(true)
                    }
                }
            }
    }
}

/// The one setup progress bar. It fills in place with `Motion.quick`, and
/// jumps with Reduce Motion on.
private struct OnboardingProgressView: View {
    /// The inline navigation bar's row, so the bar sits level with the back
    /// button, where the principal toolbar item used to put it.
    static let barRowHeight: CGFloat = 44
    static let barWidth: CGFloat = 140

    let fraction: Double

    var body: some View {
        ProgressView(value: fraction)
            .frame(width: Self.barWidth)
            .motion(Motion.quick, value: fraction)
            .accessibilityLabel("Setup progress")
    }
}

#Preview {
    OnboardingFlowView(viewModel: OnboardingViewModel())
}
