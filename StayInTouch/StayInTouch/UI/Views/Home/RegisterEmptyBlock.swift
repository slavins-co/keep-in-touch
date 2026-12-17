//
//  RegisterEmptyBlock.swift
//  KeepInTouch
//
//  The empty block that replaces the register on Home (P11, #456) and the
//  Contacts tab (P30, #458): a scrolling leading block at the 24 pt edge,
//  the headline, 8 pt, the line in `secondaryText`, then the action as a
//  full-width ink capsule (DESIGN.md States, Home).
//

import SwiftUI

/// A leading block at the 24 pt edge that scrolls, so its action never sits
/// under the tab bar at accessibility sizes.
struct RegisterEmptyBlock<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DS.Spacing.xxl)
            .padding(.top, DS.Spacing.sm)
            .padding(.bottom, DS.Spacing.xxxl)
        }
        .background(DS.Colors.paper)
    }
}

/// The headline (a header for VoiceOver) and its line.
struct RegisterEmptyText: View {
    let headline: String
    let line: String

    var body: some View {
        Text(headline)
            .font(DS.Typography.homeHeadline)
            .foregroundStyle(DS.Colors.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        Text(line)
            .font(DS.Typography.body)
            .foregroundStyle(DS.Colors.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// One full-width ink capsule; the label wraps rather than truncating.
/// While busy it shows a spinner and stays disabled (I15).
struct RegisterEmptyAction<Label: View>: View {
    let isBusy: Bool
    let action: () -> Void
    @ViewBuilder var label: Label

    var body: some View {
        Button(action: action) {
            SwiftUI.Group {
                if isBusy {
                    ProgressView()
                        .tint(DS.Colors.onInk)
                } else {
                    label
                        .font(DS.Typography.button)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(DS.Colors.ink)
        .onInkProminentLabel()
        .disabled(isBusy)
        .padding(.top, DS.Spacing.sm)
    }
}
