//
//  WidgetPreviews.swift
//  KeepInTouchWidget
//
//  Design-audit previews for the widgets (inventory W1-W25). One preview per
//  renderable state, named "Widget, W<n> <state>", in inventory order. The
//  widget target cannot see the app's PreviewFixtures, so fixtures live here.
//
//  Skipped (no production-free way to draw): W10 group filter and W25
//  configuration UI (system chrome), W12 gallery placeholder (the existing
//  previews feed .placeholder), W13 (same render as W3 empty), W14 midnight
//  entry (time shift), W15 photo avatar (needs App Group photo), W24 deep
//  links (tap routing, no visual).
//

#if DEBUG
import SwiftUI
import WidgetKit

// MARK: - Fixtures

private enum WidgetFixtures {
    static let longName = "Maximiliana Longname-Fixture"

    static func initials(_ name: String) -> String {
        String(name.split(separator: " ").prefix(2).compactMap(\.first))
    }

    static func person(_ name: String, nickname: String? = nil, hex: String, group: String, groupHex: String, status: WidgetPersonStatus) -> OverduePerson {
        OverduePerson(
            id: UUID(), displayName: name, nickname: nickname,
            initials: initials(name), avatarColorHex: hex,
            groupName: group, groupColorHex: groupHex, status: status
        )
    }

    static func birthday(_ name: String, nickname: String? = nil, hex: String, days: Int) -> BirthdaySummary {
        BirthdaySummary(
            id: UUID(), displayName: name, nickname: nickname,
            initials: initials(name), avatarColorHex: hex,
            daysUntil: days, nextOccurrence: Date()
        )
    }

    static let kate = person("Kate Bell", hex: "#FF6B6B", group: "Weekly", groupHex: "#4ECDC4", status: .overdue(daysOverdue: 5))
    static let daniel = person("Daniel Higgins", hex: "#4ECDC4", group: "Monthly", groupHex: "#FFD166", status: .overdue(daysOverdue: 1))
    static let anna = person("Anna Haro", hex: "#FFD166", group: "Quarterly", groupHex: "#A78BFA", status: .dueSoon(daysUntilDue: 2))
    static let mom = birthday("Mom", hex: "#A78BFA", days: 0)
    static let hank = birthday("Hank Zakroff", hex: "#FF6B6B", days: 3)
    static let david = birthday("David Taylor", nickname: "Dave", hex: "#4ECDC4", days: 5)
    static let john = birthday("John Appleseed", hex: "#FFD166", days: 6)
    static let longPerson = person(longName, hex: "#AA96DA", group: "Bi-Weekly", groupHex: "#4ECDC4", status: .overdue(daysOverdue: 12))
    static let longBirthday = birthday(longName, hex: "#AA96DA", days: 2)

    static func snapshot(
        overdue: Int = 0, dueSoon: Int = 0, featured: [OverduePerson] = [],
        tracked: Bool = true, logged: Bool = true, trackedCount: Int = 8,
        theme: String? = nil, birthdays: [BirthdaySummary] = []
    ) -> WidgetDataProvider.Snapshot {
        WidgetDataProvider.Snapshot(
            overdueCount: overdue, dueSoonCount: dueSoon, featured: featured,
            hasTrackedPeople: tracked, hasLoggedTouch: logged, trackedCount: trackedCount,
            themeOverride: theme, upcomingBirthdays: birthdays, birthdaysFillWidget: true
        )
    }

    static let overdue = snapshot(overdue: 2, dueSoon: 1, featured: [kate, daniel, anna])
    static let birthdayOnly = snapshot(birthdays: [mom, hank])
    static let empty = snapshot(tracked: false, logged: false, trackedCount: 0)
    static let caughtUp = snapshot(trackedCount: 5)
    static let neverLogged = snapshot(logged: false, trackedCount: 5)
    static let longNames = snapshot(overdue: 1, featured: [longPerson])
    static let darkTheme = snapshot(overdue: 2, dueSoon: 1, featured: [kate, daniel, anna], theme: "dark")
    static let dueSoonOnly = snapshot(dueSoon: 2, featured: [anna, person("Hank Zakroff", hex: "#FF6B6B", group: "Monthly", groupHex: "#FFD166", status: .dueSoon(daysUntilDue: 1))])

    static func entry(_ snapshot: WidgetDataProvider.Snapshot, pro: Bool = true) -> OverdueEntry {
        // The widget reads the entitlement from the App Group cache at render time.
        EntitlementCache.write(isPro: pro)
        return OverdueEntry(date: .now, configuration: OverdueWidgetConfigurationIntent(), snapshot: snapshot)
    }

    static func birthdayEntry(_ birthdays: [BirthdaySummary], pro: Bool = true) -> BirthdayEntry {
        EntitlementCache.write(isPro: pro)
        return BirthdayEntry(date: .now, birthdays: birthdays, themeOverride: nil)
    }
}

// MARK: - Home screen: OverdueWidget

#Preview("Widget, W1 small overdue", as: .systemSmall) {
    OverdueWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.overdue)
}

#Preview("Widget, W2 small birthday layout", as: .systemSmall) {
    OverdueWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.birthdayOnly)
}

#Preview("Widget, W3 small empty (also W13)", as: .systemSmall) {
    OverdueWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.empty)
}

#Preview("Widget, W4 small all caught up", as: .systemSmall) {
    OverdueWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.caughtUp)
}

#Preview("Widget, W5 small never logged", as: .systemSmall) {
    OverdueWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.neverLogged)
}

#Preview("Widget, W6 medium typical", as: .systemMedium) {
    OverdueWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.overdue)
}

#Preview("Widget, W7 medium due soon header", as: .systemMedium) {
    OverdueWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.dueSoonOnly)
}

#Preview("Widget, W8 medium all caught up", as: .systemMedium) {
    OverdueWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.caughtUp)
}

#Preview("Widget, W9 small long name", as: .systemSmall) {
    OverdueWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.longNames)
}

#Preview("Widget, W11 medium dark theme override", as: .systemMedium) {
    OverdueWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.darkTheme)
}

// MARK: - Home screen: BirthdayWidget

#Preview("Widget, W16 birthday small free upsell", as: .systemSmall) {
    BirthdayWidget()
} timeline: {
    WidgetFixtures.birthdayEntry([WidgetFixtures.hank], pro: false)
}

#Preview("Widget, W17 birthday small pro", as: .systemSmall) {
    BirthdayWidget()
} timeline: {
    WidgetFixtures.birthdayEntry([WidgetFixtures.hank, WidgetFixtures.david])
}

#Preview("Widget, W17 birthday small pro empty", as: .systemSmall) {
    BirthdayWidget()
} timeline: {
    WidgetFixtures.birthdayEntry([])
}

#Preview("Widget, W18 birthday medium pro", as: .systemMedium) {
    BirthdayWidget()
} timeline: {
    WidgetFixtures.birthdayEntry([WidgetFixtures.hank, WidgetFixtures.david, WidgetFixtures.john, WidgetFixtures.longBirthday])
}

#Preview("Widget, W19 birthday small today", as: .systemSmall) {
    BirthdayWidget()
} timeline: {
    WidgetFixtures.birthdayEntry([WidgetFixtures.mom])
}

// MARK: - Lock Screen: OverdueLockScreenWidget

#Preview("Widget, W20 circular free upsell", as: .accessoryCircular) {
    OverdueLockScreenWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.overdue, pro: false)
}

#Preview("Widget, W21 circular pro", as: .accessoryCircular) {
    OverdueLockScreenWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.overdue)
}

#Preview("Widget, W22 rectangular pro", as: .accessoryRectangular) {
    OverdueLockScreenWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.overdue)
}

#Preview("Widget, W23 inline pro", as: .accessoryInline) {
    OverdueLockScreenWidget()
} timeline: {
    WidgetFixtures.entry(WidgetFixtures.overdue)
}
#endif
