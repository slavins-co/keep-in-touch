//
//  Motion.swift
//  KeepInTouch
//
//  Motion tokens and the Reduce Motion policy (design/motion.md; #403,
//  #444, #448). Every animation in the app names a token; never inline a
//  curve or a duration. Read `@Environment(\.accessibilityReduceMotion)` in
//  the view, then either:
//    - declaratively: `.motion(Motion.quick, value: isExpanded)`
//    - imperatively:  `MotionPolicy.withMotion(Motion.quick, reduceMotion: reduceMotion) { isExpanded.toggle() }`
//  With Reduce Motion on, a call either doesn't animate (the new state
//  simply appears) or, with `fadeWhenReduced`, uses `Motion.fade` for an
//  opacity-only change. Pair an edge move with
//  `MotionPolicy.transition(edge:reduceMotion:)` so it becomes opacity.
//  System sheets, swipe actions and symbol effects keep system timing.
//

import SwiftUI

enum Motion {
    /// Toggles, expand and collapse, the select-mode bar, text changing in place.
    static let quick = Animation.smooth(duration: 0.25)
    /// Banners, toasts, the onboarding-to-Home switch, tour steps.
    static let standard = Animation.smooth(duration: 0.3)
    /// Larger reveals: Stats, custom panels. System sheets keep system timing.
    static let sheet = Animation.smooth(duration: 0.35)
    /// The signature moment: the postmark landing on the stamp.
    static let postmark = Animation.spring(duration: 0.3, bounce: 0)
    /// Fades nobody triggers directly, and every Reduce Motion cross-fade.
    static let fade = Animation.easeOut(duration: 0.2)
}

enum MotionPolicy {
    /// `token` normally. With Reduce Motion on: `Motion.fade` when
    /// `fadeWhenReduced` (for opacity-only changes), otherwise nil.
    static func animation(
        _ token: Animation,
        reduceMotion: Bool,
        fadeWhenReduced: Bool = false
    ) -> Animation? {
        guard reduceMotion else { return token }
        return fadeWhenReduced ? Motion.fade : nil
    }

    /// `withAnimation(token)` that respects Reduce Motion.
    static func withMotion<Result>(
        _ token: Animation,
        reduceMotion: Bool,
        fadeWhenReduced: Bool = false,
        _ body: () throws -> Result
    ) rethrows -> Result {
        try withAnimation(animation(token, reduceMotion: reduceMotion, fadeWhenReduced: fadeWhenReduced), body)
    }

    /// Whether an entering or leaving view may move an edge. With Reduce
    /// Motion on it fades in place instead.
    static func movesEdge(reduceMotion: Bool) -> Bool {
        !reduceMotion
    }

    /// A move from `edge` combined with opacity, or opacity only with Reduce
    /// Motion on.
    static func transition(edge: Edge, reduceMotion: Bool) -> AnyTransition {
        movesEdge(reduceMotion: reduceMotion)
            ? .move(edge: edge).combined(with: .opacity)
            : .opacity
    }
}

private struct MotionModifier<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let token: Animation
    let value: V
    let fadeWhenReduced: Bool

    func body(content: Content) -> some View {
        content.animation(
            MotionPolicy.animation(token, reduceMotion: reduceMotion, fadeWhenReduced: fadeWhenReduced),
            value: value
        )
    }
}

extension View {
    /// Animates changes to `value` with `token`. With Reduce Motion on,
    /// fades with `Motion.fade` when `fadeWhenReduced`, otherwise doesn't
    /// animate.
    func motion<V: Equatable>(_ token: Animation, value: V, fadeWhenReduced: Bool = false) -> some View {
        modifier(MotionModifier(token: token, value: value, fadeWhenReduced: fadeWhenReduced))
    }
}
