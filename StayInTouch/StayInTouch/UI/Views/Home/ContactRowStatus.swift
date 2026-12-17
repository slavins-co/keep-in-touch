//
//  ContactRowStatus.swift
//  KeepInTouch
//
//  The text a register row shows (#405, #455): when they are due, and the
//  days column (calendar days since the last logged touch, I27). Brick is
//  reserved for past due; everything else reads as secondary text.
//

import Foundation

struct ContactRowStatus: Equatable {
    /// Which attention color the due text takes. `.none` = secondary text.
    enum Emphasis: Equatable {
        case none
        case dueSoon
        case overdue
    }

    /// "Last in touch 3 weeks ago" or "Not logged yet".
    let lastLoggedText: String
    /// "3 days past due", "Due today", "Due tomorrow", "Due in 12 days",
    /// "Paused". No section word: the section names the bucket.
    /// `nil` when no due date can be resolved.
    let dueText: String?
    let emphasis: Emphasis
    /// Calendar days since `lastTouchAt`; `nil` when nothing was ever
    /// logged. Never counted from the cadence anchor (I27).
    let daysSinceLogged: Int?

    /// The days column's number: "9", or an en dash when nothing is logged.
    var daysColumnText: String {
        daysSinceLogged.map(String.init) ?? "\u{2013}"
    }

    /// The days column as a line, for the stacked row at accessibility
    /// sizes: "9 days since last touch", "Not logged yet".
    var daysSinceLastTouchText: String {
        guard let days = daysSinceLogged else { return "Not logged yet" }
        return "\(Self.dayCount(days)) since last touch"
    }

    /// - Parameters:
    ///   - daysUntilDue: negative when overdue, 0 when due today.
    ///   - daysSinceLogged: days since the last logged connection; `nil`
    ///     when nothing was ever logged.
    init(status: ContactStatus, daysUntilDue: Int?, daysSinceLogged: Int?, isPaused: Bool, isSnoozed: Bool) {
        lastLoggedText = Self.lastLoggedText(daysSinceLogged: daysSinceLogged)
        self.daysSinceLogged = daysSinceLogged

        if isPaused {
            dueText = "Paused"
            emphasis = .none
        } else if isSnoozed {
            dueText = "Snoozed"
            emphasis = .none
        } else if let days = daysUntilDue {
            dueText = Self.dueText(daysUntilDue: days)
            switch status {
            case .overdue: emphasis = .overdue
            case .dueSoon: emphasis = .dueSoon
            case .onTrack, .unknown: emphasis = .none
            }
        } else {
            dueText = nil
            emphasis = .none
        }
    }

    /// Builds the row status for a person from the shared calculator.
    init(person: Person, calculator: FrequencyCalculator, cadencesById: [UUID: Cadence]) {
        // Clamped at 0: a touch logged later today (or a clock change) never
        // shows a negative count.
        let daysSinceLogged = person.lastTouchAt.map {
            max(0, calculator.calendarDaysBetween(from: $0, to: calculator.referenceDate))
        }
        self.init(
            status: calculator.status(for: person, cadencesById: cadencesById),
            daysUntilDue: calculator.daysUntilDue(for: person, cadencesById: cadencesById),
            daysSinceLogged: daysSinceLogged,
            isPaused: person.isPaused,
            isSnoozed: person.isSnoozed(at: calculator.referenceDate)
        )
    }

    private static func dueText(daysUntilDue days: Int) -> String {
        switch days {
        case ..<0: return "\(dayCount(-days)) past due"
        case 0: return "Due today"
        case 1: return "Due tomorrow"
        default: return "Due in \(dayCount(days))"
        }
    }

    private static func lastLoggedText(daysSinceLogged: Int?) -> String {
        guard let days = daysSinceLogged else { return "Not logged yet" }
        switch days {
        case ..<1: return "Last in touch today"
        case 1: return "Last in touch yesterday"
        case 2..<7: return "Last in touch \(days) days ago"
        case 7..<60:
            let weeks = days / 7
            return "Last in touch \(weeks) \(weeks == 1 ? "week" : "weeks") ago"
        case 60..<365:
            let months = max(2, monthsBetween(daysAgo: days))
            return "Last in touch \(months) months ago"
        default: return "Last in touch over a year ago"
        }
    }

    /// Whole calendar months from `days` ago to now. 360-364 days is 11, not
    /// the 12 that `days / 30` rounds to ("12 months ago" next to "over a year").
    private static func monthsBetween(daysAgo days: Int) -> Int {
        let calendar = Calendar.current
        let now = Date()
        guard let start = calendar.date(byAdding: .day, value: -days, to: now) else { return days / 30 }
        return calendar.dateComponents([.month], from: start, to: now).month ?? days / 30
    }

    private static func dayCount(_ days: Int) -> String {
        days == 1 ? "1 day" : "\(days) days"
    }
}
