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
}

private struct MotionModifier<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: V

    func body(content: Content) -> some View {
        content.animation(MotionPolicy.animation(reduceMotion: reduceMotion), value: value)
    }
}

extension View {
    /// Animates changes to `value` with the standard ease-out, or not at all
    /// when Reduce Motion is on.
    func motion<V: Equatable>(value: V) -> some View {
        modifier(MotionModifier(value: value))
    }
}
