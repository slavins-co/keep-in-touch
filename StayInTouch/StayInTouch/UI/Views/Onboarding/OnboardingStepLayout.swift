//
//  OnboardingStepLayout.swift
//  KeepInTouch
//
//  One layout for every onboarding hero step (P22, #464; DESIGN.md Layout,
//  Onboarding). A leading column at most 420 pt wide with 24 pt margins: the
//  hero stamp, the app name (Welcome only), the title, the description (two
//  lines at most) and an optional footnote, then any extra content. The
//  primary action is pinned at the same bottom position on every step, with
//  the secondary actions stacked above it as ink plain buttons. At
//  accessibility sizes the hero hides, only the primary stays pinned, and the
//  secondary actions scroll after the description so they never cover it.
//

import SwiftUI

struct OnboardingStepLayout<Hero: View, Content: View, Secondary: View, Primary: View>: View {
    /// Readable column width, also the cap on the full-width button.
    static var columnWidth: CGFloat { 420 }

    let title: String
    let message: String
    var footnote: String? = nil
    var showsAppName = false
    @ViewBuilder let hero: Hero
    @ViewBuilder let content: Content
    @ViewBuilder let secondary: Secondary
    @ViewBuilder let primary: Primary

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var placement: OnboardingActionPlacement {
        OnboardingActionPlacement(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: OnboardingMetrics.blockGap) {
                if placement.showsHero {
                    hero
                        .accessibilityHidden(true)
                }

                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    if showsAppName {
                        Text(verbatim: "Keep In Touch")
                            .font(DS.Typography.appName)
                            .foregroundStyle(DS.Colors.ink)
                    }
                    Text(title)
                        .font(DS.Typography.onboardingTitle)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .font(DS.Typography.body)
                        .foregroundStyle(DS.Colors.secondaryText)
                    if let footnote {
                        Text(footnote)
                            .font(.footnote)
                            .foregroundStyle(DS.Colors.secondaryText)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)

                content

                if placement.secondariesScroll {
                    secondaryStack
                }
            }
            .frame(maxWidth: Self.columnWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DS.Spacing.xxl)
            .padding(.top, DS.Spacing.lg)
            .padding(.bottom, DS.Spacing.xxl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(DS.Colors.paper)
        .safeAreaBar(edge: .bottom) {
            VStack(alignment: .leading, spacing: OnboardingMetrics.pinnedGap) {
                if !placement.secondariesScroll {
                    secondaryStack
                }
                primary
            }
            .frame(maxWidth: Self.columnWidth)
            .padding(.horizontal, DS.Spacing.xxl)
            .padding(.vertical, DS.Spacing.sm)
            .frame(maxWidth: .infinity)
            // A solid ground in the page color (DESIGN.md Pinned bars), with a
            // hairline at accessibility sizes, where scrolled text would
            // otherwise show through the labels.
            .background(DS.Colors.paper)
            .overlay(alignment: .top) {
                if placement.showsHairline {
                    Rectangle()
                        .fill(DS.Colors.separator)
                        .frame(height: 0.5)
                }
            }
        }
    }

    private var secondaryStack: some View {
        VStack(alignment: .leading, spacing: 0) {
            secondary
        }
    }
}

extension OnboardingStepLayout where Content == EmptyView {
    init(
        title: String,
        message: String,
        footnote: String? = nil,
        @ViewBuilder hero: () -> Hero,
        @ViewBuilder secondary: () -> Secondary,
        @ViewBuilder primary: () -> Primary
    ) {
        self.init(
            title: title,
            message: message,
            footnote: footnote,
            hero: hero,
            content: { EmptyView() },
            secondary: secondary,
            primary: primary
        )
    }
}

extension OnboardingStepLayout where Content == EmptyView, Secondary == EmptyView {
    init(
        title: String,
        message: String,
        footnote: String? = nil,
        @ViewBuilder hero: () -> Hero,
        @ViewBuilder primary: () -> Primary
    ) {
        self.init(
            title: title,
            message: message,
            footnote: footnote,
            hero: hero,
            content: { EmptyView() },
            secondary: { EmptyView() },
            primary: primary
        )
    }
}

/// Where a step's parts go at a text size (DESIGN.md Layout, Onboarding).
struct OnboardingActionPlacement: Equatable {
    let isAccessibilitySize: Bool

    /// The hero stamp shows only below accessibility sizes.
    var showsHero: Bool { !isAccessibilitySize }
    /// At accessibility sizes the secondary actions leave the pinned bar and
    /// scroll after the description; the primary stays pinned at every size.
    var secondariesScroll: Bool { isAccessibilitySize }
    /// The pinned bar's top hairline, at accessibility sizes only.
    var showsHairline: Bool { isAccessibilitySize }
}

enum OnboardingMetrics {
    /// Between the hero, the text block, extra content and scrolled actions.
    static let blockGap: CGFloat = 28
    /// Between the secondary actions and the pinned primary below them.
    static let pinnedGap: CGFloat = 4
}

/// The decorative stamp on the steps after Welcome: 44 pt, not cancelled,
/// the same on every step (DESIGN.md Stamp sizes).
struct OnboardingStepStamp: View {
    var body: some View {
        StampView(initials: "KT", colorHex: "#95E1D3", width: StampSize.onboardingStep.base)
            // The app's mark, not a person: stays a stamp in circle mode (#518).
            .environment(\.avatarStyle, .stamp)
    }
}

/// The primary action: an ink capsule, `controlSize(.large)`, no Dynamic
/// Type cap (the label wraps). While `busy` holds words, a disabled
/// `tertiarySystemFill` capsule of the same height shows a spinner and them.
struct OnboardingPrimaryButton: View {
    let title: String
    var busy: String? = nil
    /// An outcome for VoiceOver, never a gesture.
    var hint: String? = nil
    let action: () -> Void

    /// A large capsule button's height at the default size, so the slot
    /// doesn't jump when it turns busy.
    private let minHeight: CGFloat = 50

    var body: some View {
        if let busy {
            // A disabled button, so VoiceOver still says "dimmed button".
            Button {} label: {
                HStack(spacing: DS.Spacing.sm) {
                    ProgressView()
                        .tint(DS.Colors.secondaryText)
                    Text(busy)
                        .font(DS.Typography.button)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(DS.Colors.secondaryText)
                .padding(.vertical, DS.Spacing.md)
                .padding(.horizontal, DS.Spacing.lg)
                .frame(maxWidth: .infinity, minHeight: minHeight)
                .background(Color(.tertiarySystemFill), in: .capsule)
            }
            .buttonStyle(OnboardingStaticButtonStyle())
            .disabled(true)
            .accessibilityLabel(busy)
        } else {
            Button(action: action) {
                Text(title)
                    .font(DS.Typography.button)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .onInkProminentLabel()
            .accessibilityHint(hint ?? "")
        }
    }
}

/// Draws the label as is: no press or disabled dimming, so the busy
/// capsule keeps its own colors.
private struct OnboardingStaticButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}

/// A secondary action: ink, plain, on the leading edge, 44 pt tall.
struct OnboardingSecondaryButton: View {
    let title: String
    /// An outcome for VoiceOver, never a gesture.
    var hint: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(DS.Typography.button)
                .foregroundStyle(DS.Colors.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: DS.Spacing.tapTarget, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint(hint ?? "")
    }
}
