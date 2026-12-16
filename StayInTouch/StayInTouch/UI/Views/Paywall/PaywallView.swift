//
//  PaywallView.swift
//  KeepInTouch
//
//  The single Pro upgrade screen (#351, layout and states #410). Presented from
//  every gated feature via `PaywallTrigger` so the unlock experience is identical
//  everywhere. Reads the shared `PurchaseManager` from the environment; dismisses
//  itself once Pro is unlocked. The buy button reflects `productState` (loading,
//  loaded with the StoreKit price, failed) and `purchaseState` (purchasing,
//  restoring). Restore Purchases is here and in Settings.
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

    private let leadFeatures: [(icon: String, text: String)] = [
        ("infinity", "Everyone who matters, no 12-person limit"),
        (Symbols.groups, "Log a group catch-up at once"),
        (Symbols.stats, "See how you're keeping up"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                    header
                    features
                    pledge
                    // At accessibility sizes the footer scrolls with the content
                    // so the price button never gets squeezed or truncated.
                    if dynamicTypeSize.isAccessibilitySize {
                        footer
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, DS.Spacing.xl)
                .padding(.top, DS.Spacing.lg)
                .padding(.bottom, DS.Spacing.md)
            }
            .background(DS.Colors.pageBg.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                if !dynamicTypeSize.isAccessibilitySize {
                    footer
                        .padding(.horizontal, DS.Spacing.xl)
                        .padding(.top, DS.Spacing.md)
                        .padding(.bottom, DS.Spacing.sm)
                        .background(DS.Colors.pageBg)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    closeButton
                }
            }
        }
        .onAppear {
            purchaseManager.paywallAppeared()
            AnalyticsService.track("pro.paywall_shown", parameters: ["source": source])
        }
        .sensoryFeedback(.success, trigger: purchaseManager.isPro) { _, isPro in isPro }
        .onChange(of: purchaseManager.isPro) { _, isPro in
            // Unlocked (purchased or restored): close the paywall.
            if isPro { dismiss() }
        }
    }

    // MARK: - Content

    private var header: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text("A dozen friends, free.\nGot more people who matter?")
                .font(.largeTitle.bold())
                .foregroundStyle(DS.Colors.primaryText)
                .accessibilityAddTraits(.isHeader)

            Text("Pro unlocks the rest with one payment, and it's yours for good.")
                .font(.body)
                .foregroundStyle(DS.Colors.secondaryText)
        }
    }

    private var features: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            ForEach(leadFeatures, id: \.text) { feature in
                Label {
                    Text(feature.text)
                        .foregroundStyle(DS.Colors.primaryText)
                } icon: {
                    Image(systemName: feature.icon)
                        .foregroundStyle(DS.Colors.accent)
                }
                .font(.body)
            }

            Text("Plus backup import, custom frequencies and due dates, pausing people, and the full widget family.")
                .font(.subheadline)
                .foregroundStyle(DS.Colors.secondaryText)
        }
    }

    private var pledge: some View {
        Text("No ads, no account, no cloud. The alternative to charging you is selling you, and I won't.")
            .font(.subheadline)
            .foregroundStyle(DS.Colors.secondaryText)
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: DS.Spacing.sm) {
            if let message = purchaseManager.statusMessage {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }

            priceControl

            Text("One-time purchase. No subscription.")
                .font(.footnote)
                .foregroundStyle(DS.Colors.secondaryText)
                .multilineTextAlignment(.center)

            restoreButton
        }
        .motion(value: purchaseManager.productState)
        .motion(value: purchaseManager.statusMessage)
        .onChange(of: purchaseManager.statusMessage) { _, message in
            if let message { AccessibilityAnnouncer.post(message) }
        }
    }

    @ViewBuilder
    private var priceControl: some View {
        switch purchaseManager.productState {
        case .failed:
            VStack(spacing: DS.Spacing.sm) {
                Text("Couldn't reach the App Store.")
                    .font(.subheadline)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .multilineTextAlignment(.center)

                Button {
                    Task { await purchaseManager.retryProductLoad() }
                } label: {
                    Text("Try Again")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(purchaseManager.isProcessing)
                .accessibilityLabel("Try again to load the price")
            }

        case .loading:
            Button {} label: {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(true)
            .accessibilityLabel("Loading price")

        case .loaded(let product):
            Button {
                Task { await purchaseManager.purchase() }
            } label: {
                SwiftUI.Group {
                    if purchaseManager.purchaseState == .purchasing {
                        ProgressView()
                    } else if purchaseManager.purchaseState == .unlocking {
                        Text("Unlocking Pro...")
                    } else {
                        Text("Unlock Pro for \(product.displayPrice)")
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(purchaseManager.isProcessing || purchaseManager.isPurchasePending)
            .accessibilityLabel(buyAccessibilityLabel(for: product))
        }
    }

    private func buyAccessibilityLabel(for product: ProProduct) -> String {
        switch purchaseManager.purchaseState {
        case .purchasing: "Purchasing"
        case .unlocking: "Unlocking Pro"
        default: "Unlock Pro for \(product.displayPrice)"
        }
    }

    private var restoreButton: some View {
        Button {
            Task { await purchaseManager.restore() }
        } label: {
            SwiftUI.Group {
                if purchaseManager.purchaseState == .restoring {
                    ProgressView()
                } else {
                    Text("Restore Purchases")
                }
            }
            .frame(minHeight: 44)
        }
        .buttonStyle(.borderless)
        .tint(DS.Colors.accent)
        .disabled(purchaseManager.isProcessing)
        .accessibilityLabel(
            purchaseManager.purchaseState == .restoring ? "Restoring purchases" : "Restore Purchases"
        )
    }

    @ViewBuilder
    private var closeButton: some View {
        if #available(iOS 26.0, *) {
            Button(role: .close, action: close)
        } else {
            Button("Close", systemImage: "xmark", action: close)
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
    }

    private func close() {
        AnalyticsService.track("pro.paywall_dismissed", parameters: ["source": source])
        dismiss()
    }
}
