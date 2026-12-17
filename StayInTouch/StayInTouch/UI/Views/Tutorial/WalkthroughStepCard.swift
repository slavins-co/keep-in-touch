//
//  WalkthroughStepCard.swift
//  KeepInTouch
//
//  The walkthrough card (P32): a paper card with a system progress view, a
//  leading New York title, the body in `secondaryText`, an ink "Got it"
//  capsule and an ink "Skip tour", both at least 44 pt. At accessibility
//  sizes the text scrolls inside the card so the card stays in its half of
//  the screen (`maxTextHeight`).
//

import SwiftUI

struct WalkthroughStepCard: View {
    /// The card's corner: its 50 pt capsule sits 16 pt in, so 25 + 16
    /// (DESIGN.md Layout, `AO.cardRadius`).
    static let cornerRadius: CGFloat = 41
    static let sidePadding: CGFloat = 16

    let step: WalkthroughStep
    var onPrimary: () -> Void
    var onSkip: () -> Void
    /// Set at accessibility sizes: the title and body scroll within it.
    var maxTextHeight: CGFloat?

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            progress
            if let maxTextHeight {
                ScrollView { text.padding(.bottom, DS.Spacing.xl) }
                    .frame(maxHeight: maxTextHeight)
                    .scrollIndicators(.visible)
                    .mask {
                        // The last lines fade, so the cut reads as "scrolls".
                        VStack(spacing: 0) {
                            Color.black
                            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                                .frame(height: 40)
                        }
                    }
            } else {
                text
            }
            actions
        }
        .padding(.horizontal, Self.sidePadding)
        .padding(.top, 20)
        .padding(.bottom, DS.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Colors.paper, in: .rect(cornerRadius: Self.cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Self.cornerRadius)
                .strokeBorder(DS.Colors.separator, lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.18), radius: 20, y: 8)
    }

    private var progress: some View {
        let position = WalkthroughStepCard.position(of: step)
        return ProgressView(value: Double(position.index), total: Double(position.count))
            .tint(DS.Colors.ink)
            .accessibilityLabel("Tour progress")
            .accessibilityValue("Step \(position.index) of \(position.count)")
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(step.title)
                .font(DS.Typography.statusHeadline)
                .foregroundStyle(DS.Colors.primaryText)
                .accessibilityAddTraits(.isHeader)
            Text(step.body)
                .font(DS.Typography.body)
                .foregroundStyle(DS.Colors.secondaryText)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onPrimary) {
                Text(step.primaryCTA)
                    .font(DS.Typography.button)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .onInkProminentLabel()
            .accessibilityIdentifier("tutorial-primary-cta")

            if step.showsSkipButton {
                Button(action: onSkip) {
                    Text("Skip tour")
                        .font(DS.Typography.button)
                        .foregroundStyle(DS.Colors.ink)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tutorial-skip")
            }
        }
    }

    /// The step's 1-based position in the tour and the tour's length.
    static func position(of step: WalkthroughStep) -> (index: Int, count: Int) {
        let order = WalkthroughCoordinator.stepOrder
        let index = (order.firstIndex(of: step) ?? 0) + 1
        return (index, order.count)
    }
}
