//
//  BirthdayWidget.swift
//  KeepInTouchWidget
//
//  Dedicated home-screen widget (small + medium) surfacing the next
//  upcoming birthdays with day countdowns (#329). Reads only the App Group
//  Core Data store + birthday cache via WidgetDataProvider — no Contacts
//  access in the extension. Shares the next-local-midnight refresh policy
//  so "tomorrow" rolls to "today" at midnight.
//

import SwiftUI
import WidgetKit

// MARK: - Entry

struct BirthdayEntry: TimelineEntry {
    let date: Date
    let birthdays: [BirthdaySummary]
    let themeOverride: String?

    static let placeholder = BirthdayEntry(
        date: Date(),
        birthdays: [
            BirthdaySummary(id: UUID(), displayName: "Mom", nickname: nil, initials: "M", avatarColorHex: "#AA96DA", daysUntil: 1, nextOccurrence: Date()),
            BirthdaySummary(id: UUID(), displayName: "Alex Carter", nickname: nil, initials: "AC", avatarColorHex: "#FF6B6B", daysUntil: 3, nextOccurrence: Date()),
            BirthdaySummary(id: UUID(), displayName: "Sam Park", nickname: "Sam", initials: "SP", avatarColorHex: "#4ECDC4", daysUntil: 6, nextOccurrence: Date()),
        ],
        themeOverride: nil
    )
}

// MARK: - Timeline provider

struct BirthdayTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> BirthdayEntry { .placeholder }

    func getSnapshot(in context: Context, completion: @escaping (BirthdayEntry) -> Void) {
        completion(loadEntry(now: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BirthdayEntry>) -> Void) {
        let now = Date()
        let midnight = WidgetDataProvider.nextLocalMidnight(after: now)
        let entries = [loadEntry(now: now), loadEntry(now: midnight)]
        completion(Timeline(entries: entries, policy: .after(midnight)))
    }

    private func loadEntry(now: Date) -> BirthdayEntry {
        let loaded = WidgetDataProvider.loadBirthdays(now: now, limit: WidgetDataProvider.birthdayFetchLimit)
        return BirthdayEntry(date: now, birthdays: loaded.birthdays, themeOverride: loaded.theme)
    }
}

// MARK: - Entry view

struct BirthdayWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: BirthdayEntry

    /// Birthday widgets are Pro-only. Free users see the upsell placeholder.
    /// Reads the App Group cache synchronously; defaults to locked on any failure.
    private var isPro: Bool { EntitlementCache.readIsPro() }

    var body: some View {
        Group {
            if !isPro {
                WidgetProUpsellView()
            } else {
                switch family {
                case .systemSmall:
                    BirthdaySmallView(birthdays: entry.birthdays)
                case .systemMedium:
                    BirthdayMediumView(birthdays: entry.birthdays)
                default:
                    BirthdaySmallView(birthdays: entry.birthdays)
                }
            }
        }
        .environment(\.avatarStyle, AvatarStyleStore().style)
        .widgetAppTheme(entry.themeOverride)
    }
}

// MARK: - Small

/// Up to 2 rows, one per birthday day (a shared day shows its stamps on their
/// own line), on the Overdue widget's skeleton (P31). At accessibility sizes
/// one row, no stamp. The tap opens the one person, or the overview when the
/// day is shared or two days show (I49).
struct BirthdaySmallView: View {
    let birthdays: [BirthdaySummary]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isAccessibilitySize: Bool { dynamicTypeSize.isAccessibilitySize }

    private var cohorts: [BirthdayCohort] {
        Array(WidgetDataProvider.birthdayCohortsByDay(from: birthdays).prefix(isAccessibilitySize ? 1 : WidgetMetrics.smallRows))
    }

    private var tapURL: URL {
        cohorts.count == 1 ? cohorts[0].tapURL : DeepLinkRoute.overdue.url()
    }

    var body: some View {
        Group {
            if cohorts.isEmpty {
                BirthdayEmptyView()
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(cohorts, id: \.primary.id) { cohort in
                        WidgetRowView(content: WidgetRowContent(cohort: cohort), compact: true, showsStamp: !isAccessibilitySize)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .widgetURL(tapURL)
            }
        }
        .dynamicTypeSize(...WidgetMetrics.typeCap)
    }
}

// MARK: - Medium

/// "Birthdays" with an outline cake, then up to 3 rows: the name over
/// "Birthday in 3 days". At accessibility sizes no header and 2 rows.
struct BirthdayMediumView: View {
    let birthdays: [BirthdaySummary]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isAccessibilitySize: Bool { dynamicTypeSize.isAccessibilitySize }
    private var maxRows: Int {
        isAccessibilitySize ? WidgetMetrics.mediumRowsAtAccessibilitySizes : WidgetMetrics.mediumRows
    }
    private var rows: [BirthdaySummary] { Array(birthdays.prefix(maxRows)) }

    /// "and 2 more" only when everyone listed shares one day and more share it.
    private var overflow: Int {
        guard !isAccessibilitySize, let first = birthdays.first,
              birthdays.allSatisfy({ $0.daysUntil == first.daysUntil }) else { return 0 }
        return max(0, birthdays.count - maxRows)
    }

    var body: some View {
        Group {
            if rows.isEmpty {
                BirthdayEmptyView()
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    if !isAccessibilitySize {
                        Label("Birthdays", systemImage: "birthday.cake")
                            .labelStyle(WidgetTightLabelStyle())
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Palette.secondaryText)
                    }
                    rowList
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .dynamicTypeSize(...WidgetMetrics.typeCap)
    }
}

extension BirthdayMediumView {
    /// Each birthday links to its person; "and 2 more" when one day overflows.
    private var rowList: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(rows, id: \.id) { birthday in
                Link(destination: DeepLinkRoute.person(birthday.id).url()) {
                    WidgetRowView(content: WidgetRowContent(birthday: birthday))
                }
            }
            if overflow > 0 {
                Text("and \(overflow) more")
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryText)
                    .padding(.leading, StampSize.widget.base + StampSpacing.toTextInChips)
            }
        }
    }
}

/// An outline glyph 4 pt from its words.
struct WidgetTightLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon
            configuration.title
        }
    }
}

// MARK: - Empty

/// Leading words, no glyph, as the Overdue widget's empty state.
struct BirthdayEmptyView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("No birthdays this week")
                .font(.system(.headline, design: .serif, weight: .semibold))
                .foregroundStyle(.primary)
                .widgetAccentable()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(DeepLinkRoute.overdue.url())
        .dynamicTypeSize(...WidgetMetrics.typeCap)
    }
}

// MARK: - Widget

struct BirthdayWidget: Widget {
    let kind: String = "BirthdayWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: BirthdayTimelineProvider()) { entry in
            BirthdayWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Birthdays")
        .description("The next birthdays among the people you track, with day countdowns.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Previews

#Preview(as: .systemSmall) {
    BirthdayWidget()
} timeline: {
    BirthdayEntry.placeholder
    BirthdayEntry(date: Date(), birthdays: [], themeOverride: nil)
}

#Preview(as: .systemMedium) {
    BirthdayWidget()
} timeline: {
    BirthdayEntry.placeholder
    BirthdayEntry(date: Date(), birthdays: [], themeOverride: nil)
}
