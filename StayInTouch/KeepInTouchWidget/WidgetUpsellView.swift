//
//  WidgetUpsellView.swift
//  KeepInTouchWidget
//
//  Pro-locked placeholder for free users on Pro-only widget surfaces
//  (birthday widgets, lock-screen / StandBy accessories). Renders in place of
//  real content — the widget stays in the gallery so the lock reads as a
//  "Pro feature", matching the in-app gating UX (#351, PR6). Tapping deep-links
//  to the paywall via `DeepLinkRoute.paywall`.
//
//  Container background is supplied by the caller's `.widgetAppTheme(_:)`
//  (system families) or `.containerBackground(.clear, …)` (accessories), so
//  these views set only their own content + `.widgetURL`.
//

import SwiftUI
import WidgetKit

// MARK: - System (small / medium)

struct WidgetProUpsellView: View {
    /// The widget's own name, so the locked placeholder says what it is (P31).
    var title: String = "Birthdays"

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "lock")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.secondaryText)
            Text(title)
                .font(.system(.headline, design: .serif, weight: .semibold))
                .foregroundStyle(.primary)
                .widgetAccentable()
            Text("With Pro")
                .font(.footnote)
                .foregroundStyle(Palette.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(DeepLinkRoute.paywall.url())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), with Pro. Opens Keep In Touch Pro.")
    }
}

// MARK: - Accessory (lock screen / StandBy)

struct AccessoryProUpsellView: View {
    let family: WidgetFamily

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                Image(systemName: "lock")
                    .font(.title3)
            case .accessoryRectangular:
                Label("Unlock with Pro", systemImage: "lock")
                    .font(.headline)
            default:
                // accessoryInline + any future accessory family
                Label("Keep In Touch Pro", systemImage: "lock")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(DeepLinkRoute.paywall.url())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Keep In Touch Pro. Unlock to use this widget.")
    }
}
