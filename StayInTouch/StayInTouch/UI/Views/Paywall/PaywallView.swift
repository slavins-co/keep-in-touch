//
//  PaywallView.swift
//  KeepInTouch
//
//  The single Pro upgrade screen (#351, layout and states #410, redesign #466).
//  Presented from every gated feature via `PaywallTrigger` so the unlock
//  experience is identical everywhere. Reads the shared `PurchaseManager` from
//  the environment; dismisses itself once Pro is unlocked.
//
//  The purchase block (one status slot, the buy button at the StoreKit price,
//  the license line, the one-time line and Restore) is pinned in `safeAreaBar`.
//  At accessibility sizes the last two scroll with the pitch, so the rest fits
//  a small phone with nothing cut off, and Ask to Buy's pending note and the
//  license are always in view (P24, I54, #563). What it shows comes from
//  `PaywallFooterContent`.
//

import SwiftUI

/// Identifies a paywall presentation and carries the analytics source. Use with
/// `.sheet(item:)` so presentation can't get stuck on a stale boolean.
struct PaywallTrigger: Identifiable, Equatable {
    let id = UUID()
    /// Analytics source, e.g. "settings_upgrade", "cap_settings", "feature_stats".
    let source: String
}

struct PaywallView: View {
    let source: String

    @EnvironmentObject private var purchaseManager: PurchaseManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// One column for the feature glyphs, so the three lines share a leading edge.
    @ScaledMetric(relativeTo: .body) private var featureIconWidth: CGFloat = 28

    private let leadFeatures: [(icon: String, text: LocalizedStringKey)] = [
        ("infinity", "Everyone who matters, no 12-person limit"),
        (Symbols.groups, "Log a group catch-up at once"),
        (Symbols.stats, "See how you're keeping up"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView { scrollContent }
            .scrollBounceBehavior(.basedOnSize)
            .background(DS.Colors.background.ignoresSafeArea())
            .safeAreaBar(edge: .bottom) {
                PaywallPurchaseBlock(content: footerContent)
            }
            // The title is for VoiceOver and the app switcher; the hero stays
            // the visible heading.
            .navigationTitle("Keep In Touch Pro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(removing: .title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        .onAppear {
            purchaseManager.paywallAppeared()
            AnalyticsService.track("pro.paywall_shown", parameters: ["source": source])
        }
        // Here, not on the close button, so a swipe down counts too (#604).
        .onDisappear {
            guard !purchaseManager.isPro else { return }
            AnalyticsService.track("pro.paywall_dismissed", parameters: ["source": source])
        }
        .sensoryFeedback(.success, trigger: purchaseManager.isPro) { _, isPro in isPro }
        .onChange(of: purchaseManager.isPro) { _, isPro in
            // Unlocked (purchased or restored): close the paywall.
            if isPro { dismiss() }
        }
    }

    private var footerContent: PaywallFooterContent {
        PaywallFooterContent(
            productState: purchaseManager.productState,
            purchaseState: purchaseManager.purchaseState,
            statusMessage: purchaseManager.statusMessage
        )
    }

    // MARK: - Content

    private var scrollContent: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxl) {
            header
            features
            Text("No ads, no account, no cloud.")
                .font(DS.Typography.meta)
                .foregroundStyle(DS.Colors.secondaryText)
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    PaywallOneTimeLine()
                    if footerContent.status == nil {
                        PaywallRestoreButton(isEnabled: footerContent.restoreEnabled)
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DS.Spacing.xxl)
        .padding(.top, DS.Spacing.sm)
        .padding(.bottom, DS.Spacing.xxl)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text("A dozen friends, free.\nGot more people who matter?")
                .font(DS.Typography.onboardingTitle)
                .foregroundStyle(DS.Colors.primaryText)
                .accessibilityAddTraits(.isHeader)

            Text("Pro unlocks the rest with one payment, and it's yours for good.")
                .font(DS.Typography.body)
                .foregroundStyle(DS.Colors.secondaryText)
        }
    }

    private var features: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.cardPadding) {
            ForEach(leadFeatures, id: \.icon) { feature in
                Label {
                    Text(feature.text)
                } icon: {
                    Image(systemName: feature.icon)
                        .foregroundStyle(DS.Colors.secondaryText)
                        .frame(width: featureIconWidth)
                }
                .font(DS.Typography.body)
                .foregroundStyle(DS.Colors.primaryText)
            }

            Text("Plus backup import, custom frequencies and due dates, pausing people, and the full widget family.")
                .font(DS.Typography.meta)
                .foregroundStyle(DS.Colors.secondaryText)
        }
    }

}

// MARK: - License line

/// The license statement and terms link, shown before any purchase. One link
/// for the whole line, so the 44 pt target doesn't cost a second row. Primary
/// text sets it off from the gray fine print.
private struct PaywallLicenseLink: View {
    var body: some View {
        Link(destination: PaywallFooterContent.licenseTermsURL) {
            Text("\(Text(PaywallFooterContent.licenseStatement).foregroundStyle(DS.Colors.primaryText)) \(Text(PaywallFooterContent.licenseLinkTitle).underline())")
                .font(.subheadline)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: DS.Spacing.tapTarget, alignment: .leading)
                .contentShape(.rect)
        }
        .accessibilityLabel("\(PaywallFooterContent.licenseStatement) \(PaywallFooterContent.licenseLinkTitle)")
    }
}

// MARK: - Purchase block

/// The pinned bottom block: status slot, primary button and the license line,
/// then the one-time line and Restore below accessibility sizes. Restore is
/// pinned at every size beside a message: most messages are about buying or
/// restoring, and someone who has paid must not see only Buy. Every action
/// goes straight to `PurchaseManager`. It can't scroll, so it must fit a small
/// phone at every text size (`LayoutOverflowTests`).
struct PaywallPurchaseBlock: View {
    let content: PaywallFooterContent

    @EnvironmentObject private var purchaseManager: PurchaseManager
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Where the pinned sentences stop growing. Larger, they push each other
    /// off a small phone; the price has no limit.
    private let largestSentenceSize: DynamicTypeSize = .accessibility2

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            if let status = content.status {
                Text(status)
                    .font(DS.Typography.meta)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .dynamicTypeSize(...largestSentenceSize)
                    .accessibilitySortPriority(2)
            }

            primaryButton

            // Pinned at every size, so it's in view whenever Buy is.
            // VoiceOver reads it before the button, so it's heard before buying.
            PaywallLicenseLink()
                .dynamicTypeSize(...largestSentenceSize)
                .accessibilitySortPriority(1)

            if !dynamicTypeSize.isAccessibilitySize {
                PaywallOneTimeLine()
                PaywallRestoreButton(isEnabled: content.restoreEnabled)
            } else if content.status != nil {
                PaywallRestoreButton(isEnabled: content.restoreEnabled)
                    .dynamicTypeSize(...largestSentenceSize)
            }
        }
        .accessibilityElement(children: .contain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DS.Spacing.xxl)
        .padding(.top, DS.Spacing.sm)
        .padding(.bottom, DS.Spacing.xs)
        // A solid ground in the page color (DESIGN.md Pinned bars), with a
        // hairline at accessibility sizes, where scrolled text would
        // otherwise show through the labels.
        .background(DS.Colors.background)
        .overlay(alignment: .top) {
            if dynamicTypeSize.isAccessibilitySize {
                Rectangle()
                    .fill(DS.Colors.separator)
                    .frame(height: 0.5)
            }
        }
        .motion(Motion.quick, value: content)
        .onChange(of: content.status) { _, status in
            if let status { AccessibilityAnnouncer.post(status) }
        }
    }

    @ViewBuilder
    private var primaryButton: some View {
        switch content.primary {
        case .buy(let title):
            Button {
                Task { await purchaseManager.purchase() }
            } label: {
                // Wraps instead of truncating at accessibility sizes: the
                // price must always show (I54).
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
            .accessibilityLabel(title)

        case .waiting(let title):
            PaywallBusyCapsule(title: title, showsSpinner: false)

        case .busy(let words):
            PaywallBusyCapsule(title: words, showsSpinner: true)

        case .retry:
            Button {
                Task { await purchaseManager.retryProductLoad() }
            } label: {
                Text("Try again")
                    .font(DS.Typography.button)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .accessibilityLabel("Try again to load the price")
        }
    }
}

private struct PaywallOneTimeLine: View {
    var body: some View {
        Text("One-time purchase. No subscription.")
            .font(.footnote)
            .foregroundStyle(DS.Colors.secondaryText)
    }
}

private struct PaywallRestoreButton: View {
    let isEnabled: Bool

    @EnvironmentObject private var purchaseManager: PurchaseManager

    var body: some View {
        Button {
            Task { await purchaseManager.restore() }
        } label: {
            Text("Restore purchases")
                .font(DS.Typography.button)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: DS.Spacing.tapTarget, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .disabled(!isEnabled)
    }
}

/// The primary slot while buying is blocked: a readable label (and a spinner
/// while something is in flight) on a quiet capsule, instead of a disabled
/// ink button whose gray label is hard to read (P24). VoiceOver reads it as a
/// dimmed button.
private struct PaywallBusyCapsule: View {
    let title: String
    let showsSpinner: Bool

    /// The height of a large capsule button at the default size, so the
    /// slot doesn't jump; larger text grows it through the padding.
    private let minHeight: CGFloat = 50

    var body: some View {
        Button {} label: {
            HStack(spacing: DS.Spacing.sm) {
                if showsSpinner {
                    ProgressView()
                        .tint(DS.Colors.secondaryText)
                }
                Text(title)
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
        .buttonStyle(PaywallStaticButtonStyle())
        .disabled(true)
        .accessibilityLabel(title)
    }
}

/// Draws the label as is, never dimmed: the capsule's colors already say
/// "not now", and the label stays readable.
private struct PaywallStaticButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}
