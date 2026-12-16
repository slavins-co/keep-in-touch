//
//  Motion.swift
//  KeepInTouch
//
//  Reduce-motion-aware animation helper (issue #403, I1). One rule: state
//  changes ease out over 0.2s, and with Reduce Motion on they do not animate
//  (the new state simply appears). Read `@Environment(\.accessibilityReduceMotion)`
//  in the view, then either:
//    - declaratively: `.motion(value: isExpanded)`
//    - imperatively:  `MotionPolicy.withMotion(reduceMotion: reduceMotion) { isExpanded.toggle() }`
//  Symbol effects (`.bounce`, `.replace`) already honor Reduce Motion in the
//  system and do not need this helper. Existing `DS.Motion` durations are
//  unrelated and untouched.
//

import SwiftUI

enum MotionPolicy {
    /// Seconds for the standard ease-out.
    static let duration: TimeInterval = 0.2

    /// The animation to use: ease-out normally, nil when Reduce Motion is on.
    static func animation(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: duration)
    }

    /// `withAnimation` that respects Reduce Motion.
    static func withMotion<Result>(
        reduceMotion: Bool,
        _ body: () throws -> Result
    ) rethrows -> Result {
        try withAnimation(animation(reduceMotion: reduceMotion), body)
    }

    // MARK: Sites that keep their own timing (#444)
    // Until the motion tokens land (P36), these keep each call site's current
    // animation and only add the Reduce Motion behavior from motion.md rule 10.

    /// `base` normally. With Reduce Motion on: the standard fade when
    /// `fadeWhenReduced` (for opacity-only transitions), otherwise nil.
    static func animation(
        _ base: Animation,
        reduceMotion: Bool,
        fadeWhenReduced: Bool = false
    ) -> Animation? {
        guard reduceMotion else { return base }
        return fadeWhenReduced ? animation(reduceMotion: false) : nil
    }

    /// `withAnimation(base)` that respects Reduce Motion.
    static func withMotion<Result>(
        _ base: Animation,
        reduceMotion: Bool,
        fadeWhenReduced: Bool = false,
        _ body: () throws -> Result
    ) rethrows -> Result {
        try withAnimation(animation(base, reduceMotion: reduceMotion, fadeWhenReduced: fadeWhenReduced), body)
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
    let value: V
    var base: Animation?
    var fadeWhenReduced = false

    func body(content: Content) -> some View {
        content.animation(resolved, value: value)
    }

    private var resolved: Animation? {
        guard let base else { return MotionPolicy.animation(reduceMotion: reduceMotion) }
        return MotionPolicy.animation(base, reduceMotion: reduceMotion, fadeWhenReduced: fadeWhenReduced)
    }
}

extension View {
    /// Animates changes to `value` with the standard ease-out, or not at all
    /// when Reduce Motion is on.
    func motion<V: Equatable>(value: V) -> some View {
        modifier(MotionModifier(value: value))
    }

    /// Animates changes to `value` with `base`. With Reduce Motion on, fades
    /// when `fadeWhenReduced`, otherwise doesn't animate.
    func motion<V: Equatable>(_ base: Animation, value: V, fadeWhenReduced: Bool = false) -> some View {
        modifier(MotionModifier(value: value, base: base, fadeWhenReduced: fadeWhenReduced))
    }
}
