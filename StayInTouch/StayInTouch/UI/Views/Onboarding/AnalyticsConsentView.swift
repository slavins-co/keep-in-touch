//
//  AnalyticsConsentView.swift
//  KeepInTouch
//

import SwiftUI

/// Asks once whether to share anonymous usage stats (#570). Both answers are
/// the same button, pinned together, so neither is suggested. Their labels stay
/// short enough for one line at the largest text size, or one would be bigger.
struct AnalyticsConsentView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingStepLayout(
            title: "Share anonymous usage stats?",
            message: "Which features you use and how often. Never names, contacts or notes.",
            footnote: "Sent with device and app details, such as model, language and time zone, and a scrambled install ID. Change this anytime in Settings."
        ) {
            OnboardingStepStamp()
        } primary: {
            VStack(spacing: DS.Spacing.sm) {
                choice("Share", share: true)
                choice("Don't share", share: false)
            }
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
