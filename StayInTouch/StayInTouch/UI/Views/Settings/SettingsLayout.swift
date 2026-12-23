//
//  SettingsLayout.swift
//  KeepInTouch
//
//  Structure of the Settings screen (#408): section order, Help rows with the
//  debug-only test notification, Pro row text and the row symbols. Kept out
//  of the view so the order and the Release gating are unit-testable.
//

import Foundation

/// Settings sections, top to bottom. Pro sits near the bottom, above About.
/// "Reset last contact dates" has its own section after People (P26), set
/// apart from the navigation rows because it rewrites every last touch.
enum SettingsSection: CaseIterable {
    case people
    case reset
    case general
    case help
    case pro
    case about
}

/// Rows in the Help section. `sendTestNotification` exists only in DEBUG
/// builds; Release shows the first three.
enum SettingsHelpRow: Equatable {
    case showMeAround
    case resetTips
    case sampleData
    case sendTestNotification

    static func rows(includeDebugRows: Bool) -> [SettingsHelpRow] {
        let rows: [SettingsHelpRow] = [.showMeAround, .resetTips, .sampleData]
        return includeDebugRows ? rows + [.sendTestNotification] : rows
    }

    /// The rows for this build configuration.
    static var current: [SettingsHelpRow] {
        #if DEBUG
        rows(includeDebugRows: true)
        #else
        rows(includeDebugRows: false)
        #endif
    }

    var title: String {
        switch self {
        case .showMeAround: "Show me around"
        case .resetTips: "Reset tips"
        case .sampleData: "Try with sample data"
        case .sendTestNotification: "Send test notification"
        }
    }

    var systemImage: String {
        switch self {
        case .showMeAround: SettingsSymbol.showMeAround
        case .resetTips: SettingsSymbol.resetTips
        case .sampleData: SettingsSymbol.sampleData
        case .sendTestNotification: SettingsSymbol.testNotification
        }
    }
}

/// Text for the single Pro row and for Pro-locked rows.
enum SettingsProRow {
    static let title = "Keep In Touch Pro"

    /// Trailing secondary text on locked rows, read by VoiceOver too.
    static let lockedBadge = "Pro"

    /// "Active" for Pro users; the price for free users once the product has
    /// loaded, otherwise nothing.
    static func trailingText(isPro: Bool, displayPrice: String?) -> String? {
        isPro ? "Active" : displayPrice
    }
}

/// The Reset section's one row (P26). Its confirmation stays (I19).
enum SettingsResetRow {
    static let title = "Reset last contact dates…"
    static let footer = "Everyone starts fresh from today. History is kept."
}

/// "Erase all data", last on Data & privacy (#536).
enum SettingsEraseRow {
    static let title = "Erase all data…"
    static let footer = "Removes everything in Keep In Touch. Your Contacts app isn't changed."
    static let confirmTitle = "Erase all data?"
    /// Typed to turn the erase button on (Brad, 2026-12-23).
    static let confirmWord = "goodbye"
    static let confirmAction = "Erase all data"
    static let exportAction = "Export first"
    static let failure = "Couldn't erase your data. Nothing was removed."
    static let doneAnnouncement = "All data erased."

    /// The instruction comes first: at the largest text size only the first
    /// line or two fit above the keyboard.
    static func confirmMessage(isPro: Bool) -> String {
        "Type \"\(confirmWord)\" to erase everyone, your history, notes, groups and settings. This can't be undone. "
            + (isPro ? "Your Contacts app and Pro stay as they are." : "Your Contacts app isn't changed.")
    }

    static func isConfirmed(_ typed: String) -> Bool {
        typed.trimmingCharacters(in: .whitespaces).lowercased() == confirmWord
    }
}

/// Copy for the Manage lists (P28).
enum ManageListText {
    /// "until Dec 20", with the year only when it isn't this year.
    static func snoozedUntil(_ date: Date, relativeTo now: Date = Date(), calendar: Calendar = .current) -> String {
        "until \(date.shortDisplay(relativeTo: now, calendar: calendar))"
    }
}

/// SF Symbols used by Settings rows (outline, rendered monochrome).
enum SettingsSymbol {
    static let frequencies = "repeat"
    static let groups = Symbols.people
    static let paused = Symbols.paused
    static let snoozed = Symbols.snoozed
    static let addFromContacts = "person.crop.circle.badge.plus"
    static let resetLastContact = "arrow.counterclockwise"
    static let notifications = Symbols.bell
    static let appearance = "circle.lefthalf.filled"
    static let avatars = "person.crop.circle"
    static let showNicknames = "person.text.rectangle"
    static let dataAndPrivacy = "hand.raised"
    static let eraseAllData = "trash"
    static let stats = Symbols.stats
    static let showMeAround = "questionmark.circle"
    static let resetTips = "lightbulb"
    static let sampleData = "wand.and.sparkles"
    static let testNotification = "bell.badge"
    static let pro = "star"
    static let contactSupport = Symbols.email
    static let privacyPolicy = Symbols.lock

    static let all: [String] = [
        frequencies, groups, paused, snoozed, addFromContacts, resetLastContact,
        notifications, appearance, avatars, showNicknames, dataAndPrivacy, eraseAllData, stats, showMeAround, resetTips,
        sampleData, testNotification, pro, contactSupport, privacyPolicy
    ]
}
