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
            OverduePerson(id: UUID(), displayName: "Jordan", nickname: nil, initials: "J", avatarColorHex: "#FFD166", groupName: "Quarterly", groupColorHex: "#A78BFA", status: .dueSoon(daysUntilDue: 2)),
        ],
        hasTrackedPeople: true,
        trackedCount: 8,
        themeOverride: nil,
        upcomingBirthdays: [
            BirthdaySummary(id: UUID(), displayName: "Mom", nickname: nil, initials: "M", avatarColorHex: "#A78BFA", daysUntil: 1, nextOccurrence: Date()),
        ],
        birthdaysFillWidget: true
    )

    static let empty = WidgetDataProvider.Snapshot(overdueCount: 0, dueSoonCount: 0, featured: [], hasTrackedPeople: false, trackedCount: 0, themeOverride: nil, upcomingBirthdays: [], birthdaysFillWidget: true)
    static let allCaughtUp = WidgetDataProvider.Snapshot(overdueCount: 0, dueSoonCount: 0, featured: [], hasTrackedPeople: true, hasLoggedTouch: true, trackedCount: 5, themeOverride: nil, upcomingBirthdays: [], birthdaysFillWidget: true)
}

extension WidgetPersonStatus {
    /// Color of the due words. Lives here (widget target) because `Color`
    /// is SwiftUI; the textual helpers are in `Shared/WidgetDataProvider.swift`
    /// so non-SwiftUI consumers (`AccessoryWidgetLogic`, tests) can reach them.
    /// Brick only on past-due words, due today included (#446); never on a
    /// count or a ring.
    var dueWordsColor: Color {
        switch self {
        case .overdue: return Palette.pastDue
        case .dueSoon: return Palette.secondaryText
        }
    }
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

struct SmallWidgetView: View {
    let snapshot: WidgetDataProvider.Snapshot

    /// The soonest-day birthday cohort to surface, when the setting is on.
    private var birthdayCohort: BirthdayCohort? {
        guard snapshot.birthdaysFillWidget else { return nil }
        return WidgetDataProvider.soonestBirthdayCohort(from: snapshot.upcomingBirthdays)
    }

    var body: some View {
        Group {
            if let first = snapshot.featured.first {
                atRiskLayout(first)
                    .widgetURL(DeepLinkRoute.overdue.url())
            } else if let cohort = birthdayCohort {
                birthdayLayout(cohort)
                    .widgetURL(cohort.tapURL)
            } else {
                EmptyStateView(hasTrackedPeople: snapshot.hasTrackedPeople, hasLoggedTouch: snapshot.hasLoggedTouch)
                    .widgetURL(DeepLinkRoute.overdue.url())
            }
        }
    }

    private func atRiskLayout(_ first: OverduePerson) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                if snapshot.overdueCount > 0 {
                    Text("\(snapshot.overdueCount)")
                        .font(.system(size: 40, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Spacer()
                    countLabelStack("overdue")
                } else {
                    Text("\(snapshot.dueSoonCount)")
                        .font(.system(size: 40, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Spacer()
                    countLabelStack("due soon")
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                WidgetAvatarView(
                    initials: first.initials,
                    colorHex: first.avatarColorHex,
                    diameter: 32
                )
                VStack(alignment: .leading, spacing: 0) {
                    Text(first.displayName)
                        .font(.caption)
                        .fontWeight(.medium)
                        .lineLimit(1)
                    Text(first.status.shortSubtitle)
                        .font(.caption2)
                        .foregroundStyle(first.status.dueWordsColor)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// The count's trailing label, badged with a cake glyph when a birthday
    /// is within the window (the small widget can't list it, so the badge
    /// signals "tap through, a birthday is coming").
    private func countLabelStack(_ text: String) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            if birthdayCohort != nil {
                Image(systemName: "birthday.cake.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.secondaryText)
            }
            Text(text)
                .font(.caption2)
                .foregroundStyle(Palette.secondaryText)
        }
        .padding(.top, 12)
    }

    private func birthdayLayout(_ cohort: BirthdayCohort) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Image(systemName: "birthday.cake.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(Palette.secondaryText)
                Spacer()
                Text(cohort.primary.countdownLabel.lowercased())
                    .font(.caption2)
                    .foregroundStyle(Palette.secondaryText)
                    .padding(.top, 8)
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                BirthdayCohortAvatars(cohort: cohort, diameter: 32)
                VStack(alignment: .leading, spacing: 0) {
                    Text(cohort.smallWidgetName)
                        .font(.caption)
                        .fontWeight(.medium)
                        .lineLimit(1)
                    Text("birthday")
                        .font(.caption2)
                        .foregroundStyle(Palette.secondaryText)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Medium widget

struct MediumWidgetView: View {
    let snapshot: WidgetDataProvider.Snapshot

    /// Birthdays that back-fill the empty rows below the at-risk list, gated by
    /// the user's setting and grouped by day. Each free row shows one day's
    /// cohort ("Daniel +2 · Birthday tomorrow", stacked avatars) so a single
    /// leftover slot conveys everyone whose birthday lands that day.
    ///
    /// We deliberately do NOT exclude people already shown as at-risk: the
    /// cohort is a "birthdays that day" group (a different fact than the SLA
    /// rows), so its count must reflect *all* same-day birthdays. Filtering out
    /// a featured person both undercounted the badge and, when that person was
    /// the only one on the soonest day, skipped the cohort to a later day with
    /// the wrong names.
    private var birthdayCohorts: [BirthdayCohort] {
        guard snapshot.birthdaysFillWidget else { return [] }
        let freeRows = max(0, WidgetDataProvider.maxFeaturedPeople - snapshot.featured.count)
        guard freeRows > 0 else { return [] }
        return Array(WidgetDataProvider.birthdayCohortsByDay(from: snapshot.upcomingBirthdays).prefix(freeRows))
    }

    var body: some View {
        if snapshot.featured.isEmpty && birthdayCohorts.isEmpty {
            EmptyStateView(hasTrackedPeople: snapshot.hasTrackedPeople, hasLoggedTouch: snapshot.hasLoggedTouch)
                .widgetURL(DeepLinkRoute.overdue.url())
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(headerText)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(Palette.secondaryText)
                    Spacer()
                }
                VStack(spacing: 8) {
                    ForEach(snapshot.featured, id: \.id) { person in
                        Link(destination: DeepLinkRoute.person(person.id).url()) {
                            personRow(person)
                        }
                    }
                    ForEach(birthdayCohorts, id: \.primary.id) { cohort in
                        Link(destination: cohort.tapURL) {
                            birthdayCohortRow(cohort)
                        }
                    }
                    if snapshot.featured.count + birthdayCohorts.count < WidgetDataProvider.maxFeaturedPeople {
                        Spacer(minLength: 0)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var headerText: String {
        let overdue = snapshot.overdueCount
        let dueSoon = snapshot.dueSoonCount
        switch (overdue, dueSoon) {
        case (0, 0): return "Upcoming birthdays"
        case (0, _): return "\(dueSoon) due soon"
        case (_, 0): return "\(overdue) overdue"
        default: return "\(overdue) overdue · \(dueSoon) due soon"
        }
    }

    private func birthdayCohortRow(_ cohort: BirthdayCohort) -> some View {
        HStack(spacing: 10) {
            BirthdayCohortAvatars(cohort: cohort, diameter: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(cohort.smallWidgetName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text("Birthday \(cohort.primary.countdownLabel)")
                    .font(.caption2)
                    .foregroundStyle(Palette.secondaryText)
            }
            Spacer(minLength: 0)
            Image(systemName: "birthday.cake.fill")
                .font(.system(size: 14))
                .foregroundStyle(Palette.secondaryText)
        }
        .contentShape(Rectangle())
    }

    private func personRow(_ person: OverduePerson) -> some View {
        HStack(spacing: 10) {
            WidgetAvatarView(
                initials: person.initials,
                colorHex: person.avatarColorHex,
                diameter: 32
            )
            VStack(alignment: .leading, spacing: 1) {
                Text(person.displayName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(person.status.subtitle)
                    .font(.caption2)
                    .foregroundStyle(person.status.dueWordsColor)
            }
            Spacer(minLength: 0)
            GroupChip(name: person.groupName, colorHex: person.groupColorHex)
        }
        .contentShape(Rectangle())
    }
}

private struct GroupChip: View {
    let name: String
    let colorHex: String?

    var body: some View {
        // The group's color is user data, shown only as a dot; the name is
        // sentence case at caption2 (11 pt), never tracked caps (#447).
        HStack(spacing: 4) {
            if let colorHex {
                Circle()
                    .fill(Color(hex: colorHex))
                    .frame(width: 6, height: 6)
            }
            Text(name)
                .font(.caption2)
                .foregroundStyle(Palette.secondaryText)
                .lineLimit(1)
        }
    }
}

// MARK: - Empty state

struct EmptyStateView: View {
    let hasTrackedPeople: Bool
    var hasLoggedTouch: Bool = false

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: hasTrackedPeople ? "hand.wave.fill" : "person.crop.circle.badge.plus")
                .font(.title)
                .foregroundStyle(Palette.secondaryText)
            Text(WidgetDataProvider.emptyStateMessage(hasTrackedPeople: hasTrackedPeople, hasLoggedTouch: hasLoggedTouch))
                .font(.caption)
                .fontWeight(.medium)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.secondaryText)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
        .description("People from a selected group who are overdue for a reach-out.")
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
