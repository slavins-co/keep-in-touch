//
//  AccessoryWidgetLogic.swift
//  KeepInTouch (Shared — compiled into main app + widget extension)
//
//  Pure layout/copy decisions for the Lock Screen and StandBy accessory
//  widgets. Extracted so the SwiftUI views stay thin and the routing
//  rules stay testable without a SwiftUI inspection dependency.
//
//  Issue #279.
//

import Foundation

enum AccessoryWidgetLogic {

    // MARK: - Circular ring fill

    enum CircularRing: Equatable {
        /// No ring drawn. Symbol-only state (all caught up or no tracked people).
        case empty
        /// Gauge fill expressed as fractions of the full circumference.
        /// Both fractions are 0...1 and their sum is ≤ 1.0 (the unfilled
        /// remainder is the on-track portion of the user's tracked set).
        ///
        /// Visual interpretation:
        /// - In fullColor mode: red arc covers `overdueFraction`, orange
        ///   arc continues for `dueSoonFraction`, the rest is unfilled.
        /// - In monochrome / accented mode: a single tinted arc fills
        ///   `overdueFraction + dueSoonFraction` of the circumference,
        ///   giving a "how bad is it" gauge — sliver = healthy, full =
        ///   everyone needs a reach-out.
        case gauge(overdueFraction: Double, dueSoonFraction: Double)
    }

    /// Decide what kind of ring (if any) the accessory circular widget should draw.
    /// The gauge fractions are computed against `trackedCount` so the ring
    /// answers "what fraction of the people I follow need attention?".
    /// `hasTrackedPeople` is accepted for call-site symmetry.
    static func ring(
        overdueCount: Int,
        dueSoonCount: Int,
        trackedCount: Int,
        hasTrackedPeople: Bool
    ) -> CircularRing {
        _ = hasTrackedPeople
        let atRisk = overdueCount + dueSoonCount
        if atRisk == 0 {
            return .empty
        }
        // Defensive: at-risk should be a subset of tracked, but if data
        // is inconsistent fall back to filling the ring proportional to
        // at-risk itself rather than dividing by zero.
        let denom = max(trackedCount, atRisk)
        return .gauge(
            overdueFraction: Double(overdueCount) / Double(denom),
            dueSoonFraction: Double(dueSoonCount) / Double(denom)
        )
    }

    // MARK: - Circular center digit

    /// Total at-risk count to render at the center of the circular widget,
    /// or nil if the widget should fall back to a symbol-only empty state.
    /// Returns `overdue + dueSoon` because the lock-screen / accented
    /// rendering mode strips the two-tone color distinction, so a single
    /// total reads more clearly than a per-bucket count.
    /// `hasTrackedPeople` is accepted for call-site symmetry; the count fields
    /// already encode the empty case.
    static func centerDigit(
        overdueCount: Int,
        dueSoonCount: Int,
        hasTrackedPeople: Bool
    ) -> String? {
        _ = hasTrackedPeople
        let total = overdueCount + dueSoonCount
        return total > 0 ? "\(total)" : nil
    }

    // MARK: - Rectangular subtitle

    /// The second line of the rectangular widget: the featured person's due
    /// words ("5 days past due"). Others at risk go on their own line,
    /// `rectangularMoreLine` (P31: no `A · B` strings).
    static func rectangularSubtitle(featuredStatus: WidgetPersonStatus) -> String {
        featuredStatus.subtitle
    }

    /// The rectangular widget's third line, "and 2 more", or nil when the
    /// featured person is the only one at risk.
    static func rectangularMoreLine(additionalAtRisk: Int) -> String? {
        additionalAtRisk > 0 ? "and \(additionalAtRisk) more" : nil
    }

    // MARK: - Rectangular birthday precedence (#329)

    /// A birthday at or within this many days outranks the overdue line on
    /// the rectangular accessory — an imminent birthday is the more
    /// time-sensitive reach-out, and the lock screen has room for only one.
    static let rectangularBirthdayThresholdDays = 2

    struct RectangularBirthday: Equatable {
        let id: UUID
        let name: String
        let daysUntil: Int
        /// People past due, mentioned after the day words (", 3 past due").
        let overdueCount: Int
        /// Others sharing the same day — rendered as a "+N" on the name. The
        /// monochrome rectangular accessory has no avatars, so the count is
        /// text-only here (the home small widgets stack avatars instead).
        let sameDayAdditional: Int

        /// Name line: "Hank" alone, "Hank +1" when others share the day.
        var displayName: String {
            sameDayAdditional > 0 ? "\(name) +\(sameDayAdditional)" : name
        }

        /// Tap target — the person when alone, the overview when several share
        /// the day (mirrors `BirthdayCohort.tapURL` so all surfaces agree).
        var tapURL: URL {
            sameDayAdditional > 0 ? DeepLinkRoute.overdue.url() : DeepLinkRoute.person(id).url()
        }

        /// Lowercase day phrase: "today" / "tomorrow" / "in N days". Shared by
        /// the subtitle and the accessibility label so the two stay in sync.
        var dayPhrase: String {
            BirthdaySummary.dayPhrase(daysUntil: daysUntil)
        }
    }

    /// The birthday to feature on the rectangular accessory, or nil to fall
    /// back to the overdue/at-risk content. Only the soonest birthday is a
    /// candidate, only when it lands within the threshold, and only when the
    /// user hasn't disabled birthday surfacing on widgets (same setting that
    /// gates the home widget's back-fill).
    static func rectangularBirthday(snapshot: WidgetDataProvider.Snapshot) -> RectangularBirthday? {
        guard
            snapshot.birthdaysFillWidget,
            let cohort = WidgetDataProvider.soonestBirthdayCohort(from: snapshot.upcomingBirthdays),
            cohort.primary.daysUntil <= rectangularBirthdayThresholdDays
        else { return nil }

        return RectangularBirthday(
            id: cohort.primary.id,
            name: cohort.primary.displayShortName,
            daysUntil: cohort.primary.daysUntil,
            overdueCount: snapshot.overdueCount,
            sameDayAdditional: cohort.additionalCount
        )
    }

    /// Second line for the rectangular birthday layout, e.g.
    /// "Birthday tomorrow, 3 past due", "Birthday today", "Birthday in 2 days".
    static func rectangularBirthdaySubtitle(_ birthday: RectangularBirthday) -> String {
        let words = "Birthday \(birthday.dayPhrase)"
        if birthday.overdueCount > 0 {
            return "\(words), \(birthday.overdueCount) past due"
        }
        return words
    }

    // MARK: - Idle (nobody at risk) copy

    /// Label for "no one at risk" on lock-screen widgets. Praise only after a
    /// touch has been logged; otherwise stay neutral (#395).
    static func idleText(hasLoggedTouch: Bool, filterName: String? = nil) -> String {
        guard hasLoggedTouch else { return "No one is due yet" }
        // Filtered to a group: say so, since others outside it may be due (#436).
        return filterName.map { "\($0) is caught up" } ?? "All caught up"
    }

    /// VoiceOver sentence for the same state.
    static func idleAccessibilityLabel(hasLoggedTouch: Bool, filterName: String? = nil) -> String {
        "Keep In Touch. \(idleText(hasLoggedTouch: hasLoggedTouch, filterName: filterName))."
    }

    // MARK: - Inline label

    struct InlineLabel: Equatable {
        let symbol: String
        let text: String
    }

    /// Composes the single-line inline widget label.
    /// Order of preference: featured overdue → featured due-soon →
    /// all-caught-up → no-tracked-people.
    /// Symbol is `person.crop.circle.fill` for any at-risk state — text
    /// carries the urgency. Empty / no-tracked states keep their own symbol.
    static func inlineLabel(snapshot: WidgetDataProvider.Snapshot) -> InlineLabel {
        if let featured = snapshot.featured.first {
            let name = featured.displayShortName
            if snapshot.overdueCount > 0 {
                return InlineLabel(
                    symbol: "person.crop.circle",
                    text: "\(snapshot.overdueCount) past due, \(name) next"
                )
            }
            if snapshot.dueSoonCount > 0 {
                return InlineLabel(
                    symbol: "person.crop.circle",
                    text: "\(snapshot.dueSoonCount) coming up, \(name) next"
                )
            }
        }
        if snapshot.hasTrackedPeople {
            return InlineLabel(symbol: "hand.wave", text: idleText(hasLoggedTouch: snapshot.hasLoggedTouch, filterName: snapshot.filterName))
        }
        return InlineLabel(symbol: "person.crop.circle.badge.plus", text: "Add someone to track")
    }

    /// Where a tap on the inline label goes: the person when only one is due,
    /// the list when several are, as on the other widgets (I49, #603). The label
    /// counts past due only, so "1 past due" opens the list if others are coming up.
    static func inlineTapURL(snapshot: WidgetDataProvider.Snapshot) -> URL {
        if let featured = snapshot.featured.first, snapshot.overdueCount + snapshot.dueSoonCount == 1 {
            return DeepLinkRoute.person(featured.id).url()
        }
        return DeepLinkRoute.overdue.url()
    }
}
