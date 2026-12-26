//
//  AnalyticsConsentView.swift
//  KeepInTouch
//

import SwiftUI

/// Asks once whether to share anonymous usage stats (#570). Both answers are
/// the same button, so neither is suggested. They fill the layout's secondary
/// slot: pinned at the bottom, or scrolling after the text at accessibility
/// sizes, where two pinned buttons would cover it.
struct AnalyticsConsentView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingStepLayout(
            title: "Share anonymous usage stats?",
            message: "Which features you use and how often. Never names, contacts or notes.",
            footnote: "Your device model, iOS version, language and a scrambled install ID go with them. Change this anytime in Settings."
        ) {
            OnboardingStepStamp()
        } secondary: {
            VStack(spacing: DS.Spacing.sm) {
                choice("Share usage stats", share: true)
                choice("Don't share", share: false)
            }
        } primary: {
            EmptyView()
        }
    }

    private func choice(_ title: String, share: Bool) -> some View {
        Button { viewModel.answerAnalytics(share: share) } label: {
            Text(title)
                .font(DS.Typography.button)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
    }
}
