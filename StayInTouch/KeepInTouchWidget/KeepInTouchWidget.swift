//
//  KeepInTouchWidget.swift
//  KeepInTouchWidget
//

import AppIntents
import SwiftUI
import UIKit
import WidgetKit

struct OverdueEntry: TimelineEntry {
    let date: Date
    let configuration: OverdueWidgetConfigurationIntent
    let snapshot: WidgetDataProvider.Snapshot
}

struct OverdueTimelineProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> OverdueEntry {
        OverdueEntry(
            date: Date(),
            configuration: OverdueWidgetConfigurationIntent(),
            snapshot: .placeholder
        )
    }

    func snapshot(for configuration: OverdueWidgetConfigurationIntent, in context: Context) async -> OverdueEntry {
        OverdueEntry(
            date: Date(),
            configuration: configuration,
            snapshot: WidgetDataProvider.loadSnapshot(groupFilter: configuredFilter(configuration), showBirthdays: configuration.showBirthdays)
        )
    }

    func timeline(for configuration: OverdueWidgetConfigurationIntent, in context: Context) async -> Timeline<OverdueEntry> {
        let now = Date()
        let filter = configuredFilter(configuration)
        let showBirthdays = configuration.showBirthdays
        let midnight = WidgetDataProvider.nextLocalMidnight(after: now)

        // Two entries: now, and the next local midnight (with its snapshot
        // computed as-of midnight so day-relative copy — "tomorrow" → "today",
        // daysOverdue increments, a birthday entering the window — rolls over
        // exactly at midnight). Reload after midnight to recompute the next day.
        let entries = [
            OverdueEntry(
                date: now,
                configuration: configuration,
                snapshot: WidgetDataProvider.loadSnapshot(now: now, groupFilter: filter, showBirthdays: showBirthdays)
            ),
            OverdueEntry(
                date: midnight,
                configuration: configuration,
                snapshot: WidgetDataProvider.loadSnapshot(now: midnight, groupFilter: filter, showBirthdays: showBirthdays)
            ),
        ]
        return Timeline(entries: entries, policy: .after(midnight))
    }

    private func configuredFilter(_ configuration: OverdueWidgetConfigurationIntent) -> UUID? {
        guard let id = configuration.group?.id, id != GroupAppEntity.allGroupsID else {
            return nil
        }
        return id
    }
}

extension WidgetDataProvider.Snapshot {
    static let placeholder = WidgetDataProvider.Snapshot(
        overdueCount: 2,
        dueSoonCount: 1,
        featured: [
            OverduePerson(id: UUID(), displayName: "Alex Carter", nickname: nil, initials: "AC", avatarColorHex: "#FF6B6B", groupName: "Weekly", groupColorHex: "#4ECDC4", status: .overdue(daysOverdue: 5)),
            OverduePerson(id: UUID(), displayName: "Samantha Park", nickname: "Sam", initials: "SP", avatarColorHex: "#4ECDC4", groupName: "Monthly", groupColorHex: "#FFD166", status: .overdue(daysOverdue: 1)),
            OverduePerson(id: UUID(), displayName: "Jordan", nickname: nil, initials: "J", avatarColorHex: "#FFD93D", groupName: "Quarterly", groupColorHex: "#A78BFA", status: .dueSoon(daysUntilDue: 2)),
        ],
        hasTrackedPeople: true,
        trackedCount: 8,
        themeOverride: nil,
        upcomingBirthdays: [
            BirthdaySummary(id: UUID(), displayName: "Mom", nickname: nil, initials: "M", avatarColorHex: "#AA96DA", daysUntil: 1, nextOccurrence: Date()),
        ],
        birthdaysFillWidget: true
    )

    static let empty = WidgetDataProvider.Snapshot(overdueCount: 0, dueSoonCount: 0, featured: [], hasTrackedPeople: false, trackedCount: 0, themeOverride: nil, upcomingBirthdays: [], birthdaysFillWidget: true)
    static let allCaughtUp = WidgetDataProvider.Snapshot(overdueCount: 0, dueSoonCount: 0, featured: [], hasTrackedPeople: true, hasLoggedTouch: true, trackedCount: 5, themeOverride: nil, upcomingBirthdays: [], birthdaysFillWidget: true)
}

// MARK: - Entry view

struct OverdueWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: OverdueEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                SmallWidgetView(snapshot: entry.snapshot)
            case .systemMedium:
                MediumWidgetView(snapshot: entry.snapshot)
            default:
                SmallWidgetView(snapshot: entry.snapshot)
            }
        }
        .environment(\.avatarStyle, AvatarStyleStore().style)
        .widgetAppTheme(entry.snapshot.themeOverride)
    }
}

extension View {
    /// Applies the app's Theme setting ("dark"/"light"/"system") to a widget:
    /// the themed paper container (#446) plus a matching color-scheme
    /// override. Shared by every home-screen widget entry view so they render
    /// with the same scheme the user picked in-app (default: follow system).
    ///
    /// The background color is resolved explicitly against a forced trait
    /// collection because `.containerBackground(_:for:)` captures its
    /// ShapeStyle outside the view's environment — `.fill.tertiary` and
    /// friends won't flip in response to an `.environment(\.colorScheme)`
    /// override applied higher up the widget's view tree.
    func widgetAppTheme(_ theme: String?) -> some View {
        let paper = UIColor(Palette.paper)
        let backgroundColor: UIColor
        switch theme {
        case "dark":
            backgroundColor = paper.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        case "light":
            backgroundColor = paper.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        default:
            backgroundColor = paper
        }

        return self
            .containerBackground(Color(uiColor: backgroundColor), for: .widget)
            .widgetColorScheme(theme)
    }

    @ViewBuilder
    private func widgetColorScheme(_ theme: String?) -> some View {
        switch theme {
        case "dark": self.environment(\.colorScheme, .dark)
        case "light": self.environment(\.colorScheme, .light)
        default: self
        }
    }
}

// MARK: - Small widget

/// Up to 2 rows (P31): the at-risk people, then a birthday cohort when the
/// setting fills free rows. At accessibility sizes one person, no stamp.
/// The tap opens the one person, or the overview when several are at risk
/// or the row is a shared birthday (I49).
struct SmallWidgetView: View {
    let snapshot: WidgetDataProvider.Snapshot

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isAccessibilitySize: Bool { dynamicTypeSize.isAccessibilitySize }
    private var rowLimit: Int { isAccessibilitySize ? 1 : WidgetMetrics.smallRows }

    private var birthdayCohorts: [BirthdayCohort] {
        guard snapshot.birthdaysFillWidget else { return [] }
        let free = max(0, rowLimit - snapshot.featured.count)
        return Array(WidgetDataProvider.birthdayCohortsByDay(from: snapshot.upcomingBirthdays).prefix(free))
    }

    private var rows: [WidgetRowContent] {
        snapshot.featured.prefix(rowLimit).map(WidgetRowContent.init(person:))
            + birthdayCohorts.map(WidgetRowContent.init(cohort:))
    }

    private var tapURL: URL {
        let atRisk = snapshot.overdueCount + snapshot.dueSoonCount
        if let first = snapshot.featured.first {
            return atRisk == 1 && birthdayCohorts.isEmpty
                ? DeepLinkRoute.person(first.id).url()
                : DeepLinkRoute.overdue.url()
        }
        if birthdayCohorts.count == 1, let cohort = birthdayCohorts.first {
            return cohort.tapURL
        }
        return DeepLinkRoute.overdue.url()
    }

    var body: some View {
        Group {
            if rows.isEmpty {
                EmptyStateView(hasTrackedPeople: snapshot.hasTrackedPeople, hasLoggedTouch: snapshot.hasLoggedTouch, filterName: snapshot.filterName)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        WidgetRowView(content: row, compact: true, showsStamp: !isAccessibilitySize)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .widgetURL(tapURL)
        .dynamicTypeSize(...WidgetMetrics.typeCap)
    }
}

// MARK: - Medium widget

/// Up to 3 rows, 2 at accessibility sizes (P31). No header, count or chips:
/// the rows are the content. Each row links to its person; a shared
/// birthday links to the overview (I49).
struct MediumWidgetView: View {
    let snapshot: WidgetDataProvider.Snapshot

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var rowLimit: Int {
        dynamicTypeSize.isAccessibilitySize ? WidgetMetrics.mediumRowsAtAccessibilitySizes : WidgetMetrics.mediumRows
    }

    private var people: [OverduePerson] { Array(snapshot.featured.prefix(rowLimit)) }

    /// Birthdays back-fill the free rows, one day's cohort per row. People
    /// already listed as at risk are not excluded: a cohort counts everyone
    /// whose birthday lands that day (#329).
    private var birthdayCohorts: [BirthdayCohort] {
        guard snapshot.birthdaysFillWidget else { return [] }
        let free = max(0, rowLimit - people.count)
        guard free > 0 else { return [] }
        return Array(WidgetDataProvider.birthdayCohortsByDay(from: snapshot.upcomingBirthdays).prefix(free))
    }

    var body: some View {
        Group {
            if people.isEmpty && birthdayCohorts.isEmpty {
                EmptyStateView(hasTrackedPeople: snapshot.hasTrackedPeople, hasLoggedTouch: snapshot.hasLoggedTouch, filterName: snapshot.filterName)
                    .widgetURL(DeepLinkRoute.overdue.url())
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(people, id: \.id) { person in
                        Link(destination: DeepLinkRoute.person(person.id).url()) {
                            WidgetRowView(content: WidgetRowContent(person: person))
                        }
                    }
                    ForEach(birthdayCohorts, id: \.primary.id) { cohort in
                        Link(destination: cohort.tapURL) {
                            WidgetRowView(content: WidgetRowContent(cohort: cohort))
                        }
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .dynamicTypeSize(...WidgetMetrics.typeCap)
    }
}

// MARK: - Empty state

/// Leading words, no glyph (P31). "All caught up." only once someone has a
/// logged touch (I27); otherwise neutral.
struct EmptyStateView: View {
    let hasTrackedPeople: Bool
    var hasLoggedTouch: Bool = false
    var filterName: String? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var headline: String {
        guard hasTrackedPeople else { return "Add someone to track" }
        return hasLoggedTouch ? WidgetDataProvider.caughtUpTitle(filterName: filterName) : "No one is due yet"
    }

    /// The second sentence: only for caught up, and not at accessibility sizes.
    private var detail: String? {
        guard hasTrackedPeople, hasLoggedTouch, !dynamicTypeSize.isAccessibilitySize else { return nil }
        return WidgetDataProvider.caughtUpDetail(filterName: filterName)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(headline)
                .font(.system(.headline, design: .serif, weight: .semibold))
                .foregroundStyle(.primary)
                .widgetAccentable()
            if let detail {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
        .dynamicTypeSize(...WidgetMetrics.typeCap)
    }
}

// MARK: - Widget

struct OverdueWidget: Widget {
    let kind: String = "OverdueWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: OverdueWidgetConfigurationIntent.self,
            provider: OverdueTimelineProvider()
        ) { entry in
            OverdueWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Keep In Touch")
        .description("People from a selected group who are past due for a reach-out.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Previews

#Preview(as: .systemSmall) {
    OverdueWidget()
} timeline: {
    OverdueEntry(date: .now, configuration: OverdueWidgetConfigurationIntent(), snapshot: .placeholder)
    OverdueEntry(date: .now, configuration: OverdueWidgetConfigurationIntent(), snapshot: .allCaughtUp)
    OverdueEntry(date: .now, configuration: OverdueWidgetConfigurationIntent(), snapshot: .empty)
}

#Preview(as: .systemMedium) {
    OverdueWidget()
} timeline: {
    OverdueEntry(date: .now, configuration: OverdueWidgetConfigurationIntent(), snapshot: .placeholder)
    OverdueEntry(date: .now, configuration: OverdueWidgetConfigurationIntent(), snapshot: .allCaughtUp)
}
