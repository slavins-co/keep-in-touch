//
//  LedgerLineView.swift
//  KeepInTouch
//
//  One line of the ledger on person detail (P19, #462; DESIGN.md Layout,
//  Ledger): the date in a 64 pt New York column, then the method and time
//  of day ("Text, evening") over the note. At accessibility sizes the date
//  sits above the entry. The year lives in the year headings, so the date
//  column never carries it.
//

import SwiftUI

/// A ledger line plus the year heading that goes above it, if any.
struct LedgerRow: Identifiable, Equatable {
    let event: TouchEvent
    /// The year to head this line with, set only where the year changes
    /// from the line above (or, for the first line, from this year).
    let yearHeading: Int?

    var id: UUID { event.id }

    /// Keeps the order given (day, then time of day; I3) and adds a year
    /// heading wherever the year changes.
    nonisolated static func rows(for events: [TouchEvent], now: Date, calendar: Calendar = .current) -> [LedgerRow] {
        var previousYear = calendar.component(.year, from: now)
        return events.map { event in
            let year = calendar.component(.year, from: event.at)
            defer { previousYear = year }
            return LedgerRow(event: event, yearHeading: year == previousYear ? nil : year)
        }
    }

    /// "Nov 21": month and day, never the year.
    nonisolated static func dateText(_ date: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            .month(.abbreviated).day()
        return date.formatted(style)
    }

    /// "Text, evening"; "In person" with no time of day.
    nonisolated static func methodText(method: TouchMethod, timeOfDay: TimeOfDay?) -> String {
        guard let timeOfDay else { return method.displayName }
        return "\(method.displayName), \(timeOfDay.rawValue.lowercased())"
    }
}

struct LedgerLineView: View {
    let event: TouchEvent

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// DESIGN.md Layout, Ledger: the date column.
    static let dateColumnWidth: CGFloat = 64

    var body: some View {
        SwiftUI.Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    dateText
                    entry
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.lg) {
                    dateText
                        .frame(width: Self.dateColumnWidth, alignment: .leading)
                    entry
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: DS.Spacing.tapTarget, alignment: .leading)
        .padding(.vertical, DS.Spacing.md)
        .overlay(alignment: .bottom) { Hairline() }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
    }

    private var dateText: some View {
        Text(LedgerRow.dateText(event.at))
            .font(DS.Typography.ledgerDate)
            .foregroundStyle(DS.Colors.secondaryText)
    }

    private var entry: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(LedgerRow.methodText(method: event.method, timeOfDay: event.timeOfDay))
                .font(DS.Typography.ledgerMethod)
                .foregroundStyle(DS.Colors.primaryText)
            if let notes = event.notes, !notes.isEmpty {
                Text(notes)
                    .font(DS.Typography.meta)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// VoiceOver keeps the year when it isn't this year, since the heading
    /// that carries it is a separate element.
    private var accessibilityDescription: String {
        let method = LedgerRow.methodText(method: event.method, timeOfDay: event.timeOfDay)
        let notes = event.notes.flatMap { $0.isEmpty ? nil : ", \($0)" } ?? ""
        return "\(method), \(event.at.shortDisplay())\(notes)"
    }
}

/// A horizontal hairline in system separator. `Divider` inside a button
/// label can turn vertical, so the ledger and "For next time" draw this.
struct Hairline: View {
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Rectangle()
            .fill(DS.Colors.separator)
            .frame(height: 1 / displayScale)
            .accessibilityHidden(true)
    }
}
