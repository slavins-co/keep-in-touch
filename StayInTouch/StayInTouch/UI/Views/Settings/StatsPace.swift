//
//  StatsPace.swift
//  KeepInTouch
//
//  Words and scale for Stats (P29). Pace reads as a word in `text`, never a
//  status color (DESIGN.md keeps brick for past-due lines). Bars span 0-150%
//  of the target, with the target a hairline at 100%.
//

import Foundation

enum StatsPace {
    /// Bars span 0 to 150% of the target (`AS.paceScale`).
    static let scale = 1.5
    /// Where the target hairline sits on the bar.
    static let targetFraction = 1 / scale

    static func percent(forRatio ratio: Double) -> Int {
        Int((ratio * 100).rounded())
    }

    static func word(forPercent percent: Int) -> String {
        if percent < 100 { return "Behind" }
        return percent == 100 ? "On pace" : "Ahead"
    }

    static func barFraction(forRatio ratio: Double) -> Double {
        min(max(ratio / scale, 0), 1)
    }

    /// One readable line for frequencies the range can't measure, in place of
    /// today's faded cards; nil when every row with people is measured.
    static func footer(for rows: [StatsSnapshot.CadenceRow], range: StatsRange) -> String? {
        let unmeasured = rows.filter { $0.trackedCount > 0 && $0.ratio == nil }
        guard !unmeasured.isEmpty else { return nil }
        let names = ListFormatter.localizedString(byJoining: unmeasured.map(\.name))
        let verb = unmeasured.count == 1 ? "needs" : "need"
        let fitsNinety = unmeasured.allSatisfy { $0.frequencyDays <= StatsRange.days90.dayCount }
        switch range {
        case .days30 where fitsNinety:
            return "\(names) \(verb) the 90-day range."
        case .days30:
            return "\(names) \(verb) a longer range."
        case .days90:
            return "\(names) \(verb) a longer range than 90 days."
        }
    }

    static func methodFooter(total: Int, range: StatsRange) -> String {
        String.inflected("^[\(total) connection](inflect: true) in the last \(range.displayName).")
    }
}
