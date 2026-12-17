//
//  ContactSettingsModel.swift
//  KeepInTouch
//
//  P20 (#463): the pure parts of the Contact Settings sheet. Snooze presets,
//  value text, the Pro gate for each row (I11, I13, I52, I53), and which
//  editors push inside the sheet's NavigationStack.
//

import Foundation

/// The snooze menu's presets (I11: 3, 7 or 14 days; a picked date is separate).
enum SnoozePreset: CaseIterable, Identifiable {
    case threeDays
    case oneWeek
    case twoWeeks

    var id: Int { days }

    var days: Int {
        switch self {
        case .threeDays: return 3
        case .oneWeek: return 7
        case .twoWeeks: return 14
        }
    }

    var title: String {
        switch self {
        case .threeDays: return "3 days"
        case .oneWeek: return "1 week"
        case .twoWeeks: return "2 weeks"
        }
    }

    func date(from now: Date = Date(), calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: days, to: now) ?? now
    }
}

enum ContactSettingsText {
    static let detailsHeader = "Details"
    static let trackingHeader = "Tracking and notifications"
    static let lockedValue = "Pro"
    static let lockedAccessibilityValue = "Pro feature"
    static let pickADate = "Pick a date"

    /// "Until Dec 21"; the year only when it isn't this year.
    static func snoozedUntil(_ date: Date, relativeTo now: Date = Date()) -> String {
        "Until \(date.shortDisplay(relativeTo: now))"
    }

    /// The Groups row's value: up to two names, then "+N".
    static func groupsSummary(_ groups: [Group]) -> String {
        guard !groups.isEmpty else { return "None" }
        let names = groups.prefix(2).map(\.name).joined(separator: ", ")
        let rest = groups.count - 2
        return rest > 0 ? "\(names) +\(rest)" : names
    }
}

enum ContactSettingsGate {
    enum RowMode: Equatable {
        case active
        case locked
    }

    enum SnoozeMode: Equatable {
        /// Pro and not snoozed: the presets menu.
        case presets
        /// Snoozed, Pro or not: "Until Dec 21" and a free "Remove snooze" (I53).
        case snoozed
        /// Free and not snoozed: "Pro" and the paywall.
        case locked
    }

    /// A Pro row stays active for a free user when its value is already set,
    /// so it shows and can be cleared for free (I53). Setting a new value is
    /// gated again in `PersonDetailView.handleSettingsAction`.
    static func rowMode(isPro: Bool, hasValue: Bool) -> RowMode {
        isPro || hasValue ? .active : .locked
    }

    static func snoozeMode(isPro: Bool, isSnoozed: Bool) -> SnoozeMode {
        if isSnoozed { return .snoozed }
        return isPro ? .presets : .locked
    }
}

/// Screens pushed inside the Contact Settings sheet (one sheet at a time).
enum ContactSettingsRoute: Hashable {
    case frequency
    case groups
    case newGroup
    case birthday
    case reminderTime
    case snoozeDate
    case customDueDate
    case resumeDate
}

extension PersonDetailSheet {
    /// Where this editor goes when Contact Settings is up: pushed inside it,
    /// or nil for the sheets that stay sheets (the paywall; the log and edit
    /// sheets never open from settings).
    var contactSettingsRoute: ContactSettingsRoute? {
        switch self {
        case .changeCadence: return .frequency
        case .manageGroups: return .groups
        case .birthdayEditor: return .birthday
        case .reminderTimePicker: return .reminderTime
        case .snoozeDatePicker: return .snoozeDate
        case .customDueDatePicker: return .customDueDate
        case .resumeDatePicker: return .resumeDate
        case .logTouch, .editTouch, .paywall: return nil
        }
    }
}
