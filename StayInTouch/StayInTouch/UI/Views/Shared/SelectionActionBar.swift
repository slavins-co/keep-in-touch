//
//  SelectionActionBar.swift
//  KeepInTouch
//

import SwiftUI

/// Floating bottom action bar shown when select mode is active.
/// Mirrors Mail/Photos: Cancel on the left, primary action on the right.
/// Optional `subtitle` renders above the buttons — used by the
/// "Forgot someone?" flow to communicate which group is being added to.
struct SelectionActionBar: View {
    let count: Int
    var subtitle: String? = nil
    let onCancel: () -> Void
    let onCommit: () -> Void

    var body: some View {
        VStack(spacing: DS.Spacing.xs) {
            if let subtitle {
                HStack(spacing: DS.Spacing.xs) {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .font(.caption)
                        .foregroundStyle(DS.Colors.secondaryText)
                    Text(subtitle)
                        .font(DS.Typography.metadata)
                        .foregroundStyle(DS.Colors.secondaryText)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, DS.Spacing.sm)
                .accessibilityElement(children: .combine)
            }

            HStack(spacing: DS.Spacing.md) {
                Button(action: onCancel) {
                    Text("Cancel")
                        .font(DS.Typography.ctaButton)
                        .foregroundStyle(DS.Colors.primaryText)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(DS.Colors.secondaryBackground)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel selection")

                Button(action: onCommit) {
                    Text(count == 0 ? commitLabel : "\(commitLabel) (\(count))")
                        .font(DS.Typography.ctaButton)
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.onInk)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(DS.Colors.ink)
                        .clipShape(Capsule())
                        .opacity(count == 0 ? DS.Colors.disabledOpacity : 1)
                }
                .buttonStyle(.plain)
                .disabled(count == 0)
                .accessibilityLabel(commitAccessibilityLabel)
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.md)
        .background(DS.Colors.ctaContainerBg)
        .overlay(alignment: .top) {
            DS.Colors.borderMedium.frame(height: 1)
        }
    }

    /// "Save changes" reads more naturally than "Log a connection" when
    /// the user is editing a prior batch via the "Forgot someone?"
    /// follow-up. Drop in the alternate label whenever a subtitle is
    /// present.
    private var commitLabel: String {
        subtitle == nil ? "Log a connection" : "Save changes"
    }

    /// Accessibility label mirrors the visual `commitLabel` so VoiceOver
    /// announces "Save changes" during the batch-edit follow-up instead
    /// of the default "Log connection" verb.
    private var commitAccessibilityLabel: String {
        if count == 0 {
            return "\(commitLabel), no contacts selected"
        }
        return "\(commitLabel) with \(count) \(count == 1 ? "contact" : "contacts")"
    }
}
