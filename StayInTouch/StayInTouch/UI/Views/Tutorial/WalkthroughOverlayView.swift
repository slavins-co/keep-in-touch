//
//  WalkthroughOverlayView.swift
//  KeepInTouch
//
//  Top-level overlay that renders the dim, the spotlight cutout around the
//  current step's anchor, and the step card. Designed to be mounted via
//  `.overlayPreferenceValue(TutorialAnchorKey.self) { ... }` so it can read
//  anchor bounds advertised by descendant views.
//
//  Only the dim ignores the safe area; the card stays inside it (P32). The
//  card's height is measured, not assumed, and at accessibility sizes the
//  card spans the margins and sits in the half away from its target.
//

import SwiftUI

struct WalkthroughOverlayView: View {
    @ObservedObject var coordinator: WalkthroughCoordinator
    let anchors: [String: Anchor<CGRect>]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var cardHeight: CGFloat = 0

    var body: some View {
        ZStack {
            if let step = coordinator.currentStep {
                ZStack {
                    dim(step: step)
                    card(step: step)
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .motion(Motion.standard, value: coordinator.currentStep, fadeWhenReduced: true)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(named: Text("Continue")) { coordinator.advance() }
        .accessibilityAction(named: Text("Skip tutorial")) { coordinator.skip() }
    }

    /// The dim with its cutout, edge to edge.
    private func dim(step: WalkthroughStep) -> some View {
        GeometryReader { geo in
            SpotlightCutoutShape(cutoutRect: resolveAnchor(for: step, in: geo) ?? .zero)
                .fill(DS.Colors.sheetOverlay, style: FillStyle(eoFill: true))
                .contentShape(Rectangle())
                .onTapGesture { /* swallow taps on dim */ }
        }
        .ignoresSafeArea()
    }

    /// The card, inside the safe area.
    private func card(step: WalkthroughStep) -> some View {
        GeometryReader { geo in
            let target = resolveAnchor(for: step, in: geo)
            let isAccessibilitySize = dynamicTypeSize.isAccessibilitySize
            let placement = WalkthroughLayout.placement(
                target: target,
                cardHeight: cardHeight,
                containerHeight: geo.size.height
            )
            WalkthroughStepCard(
                step: step,
                onPrimary: coordinator.advance,
                onSkip: coordinator.skip,
                maxTextHeight: isAccessibilitySize ? geo.size.height * 0.34 : nil
            )
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeight = $0 }
            // Placed from its measured height, so it stays hidden until measured
            // rather than drawing once at a guessed spot and jumping.
            .opacity(cardHeight > 0 ? 1 : 0)
            .frame(maxWidth: isAccessibilitySize ? .infinity : WalkthroughLayout.maxCardWidth)
            .padding(.horizontal, isAccessibilitySize ? WalkthroughStepCard.sidePadding : DS.Spacing.xl)
            .frame(width: geo.size.width)
            .position(x: geo.size.width / 2, y: placement.centerY(isAccessibilitySize: isAccessibilitySize))
        }
    }

    private func resolveAnchor(for step: WalkthroughStep, in geo: GeometryProxy) -> CGRect? {
        guard let id = step.anchorID, let anchor = anchors[id] else { return nil }
        let rect = geo[anchor]
        // A target that is off screen gets a centered card instead. "On
        // screen" means any part of it shows, so the dim (full screen) and the
        // card (safe area) agree on a target tucked under the status bar.
        let onScreen = CGRect(origin: .zero, size: geo.size).intersects(rect)
        return (rect.isEmpty || rect.isNull || !onScreen) ? nil : rect
    }
}

/// Where the card goes (P32), kept out of the view so it's testable.
enum WalkthroughLayout {
    static let maxCardWidth: CGFloat = 420
    /// Gap between the card and its target, and between the card and the
    /// safe area's edge.
    static let gap: CGFloat = 12
    static let edgeInset: CGFloat = 8

    struct Placement: Equatable {
        /// The card's center when it sits beside its target, or centered.
        let besideTarget: CGFloat
        /// The center that anchors the card to the half away from its target
        /// (accessibility sizes); equal to `besideTarget` with no target.
        let awayFromTarget: CGFloat

        func centerY(isAccessibilitySize: Bool) -> CGFloat {
            isAccessibilitySize ? awayFromTarget : besideTarget
        }
    }

    static func placement(target: CGRect?, cardHeight: CGFloat, containerHeight: CGFloat) -> Placement {
        let half = cardHeight / 2
        guard let target else {
            let center = containerHeight / 2
            return Placement(besideTarget: center, awayFromTarget: center)
        }
        let lowest = max(half + edgeInset, containerHeight - half - edgeInset)
        let highest = min(half + edgeInset, lowest)
        let below = containerHeight - target.maxY >= target.minY
        let beside = below
            ? min(lowest, target.maxY + gap + half)
            : max(highest, target.minY - gap - half)
        return Placement(besideTarget: beside, awayFromTarget: below ? lowest : highest)
    }
}
