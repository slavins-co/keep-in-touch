//
//  LogCatchUpTip.swift
//  KeepInTouch
//
//  The one contextual TipKit hint (#402). Shown on Home the first time the
//  user comes back to it (second appearance or later) - never on first
//  arrival after onboarding - and only once. Replaces the old
//  post-onboarding tour pile-up (welcome modal, auto-start walkthrough,
//  "all caught up" tip).
//

import TipKit

struct LogCatchUpTip: Tip {
    /// Suppresses the tip while the (Settings-launched) walkthrough is
    /// running. Synced by `TutorialTipGate`.
    @Parameter static var walkthroughCompleted: Bool = false

    /// True once Home lists at least one person. Set by `HomeView`.
    @Parameter static var hasPeople: Bool = false

    /// True while Home shows the row list (not the all-caught-up banner or
    /// select mode). Set by `HomeView` from `isTipEligible`.
    @Parameter static var rowsVisible: Bool = true

    /// Donated each time Home appears. The first donation is the arrival
    /// after onboarding; the tip waits for the second.
    static let homeAppeared = Event(id: "home.appeared")

    /// The tip points at rows, so it only shows while the row list is on
    /// screen (not the all-caught-up banner, not select mode).
    static func isTipEligible(showsAllCaughtUpBanner: Bool, isSelectMode: Bool) -> Bool {
        !showsAllCaughtUpBanner && !isSelectMode
    }

    var title: Text { Text("Log a catch-up") }
    var message: Text? {
        Text("Tap a person to log a call, text or visit. Swipe a row for a quick log.")
    }
    var image: Image? { Image(systemName: "person.crop.circle.badge.checkmark") }

    var rules: [Rule] {
        #Rule(Self.$walkthroughCompleted) { $0 }
        #Rule(Self.$hasPeople) { $0 }
        #Rule(Self.$rowsVisible) { $0 }
        #Rule(Self.homeAppeared) { $0.donations.count >= 2 }
    }

    var options: [TipOption] {
        MaxDisplayCount(1)
    }
}
