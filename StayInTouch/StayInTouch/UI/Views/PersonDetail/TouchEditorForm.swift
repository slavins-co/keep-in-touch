//
//  TouchEditorForm.swift
//  KeepInTouch
//
//  Shared form sections used by `LogTouchModal`, `EditTouchModal` and
//  `BulkLogTouchModal` (P14, P15): the method section (whatever the sheet
//  puts first, then time of day) and the Notes section with its one
//  500-character limit (I2). Also the log sheets' header row.
//

import SwiftUI

/// The notes field's limit and the remaining-count line (P14).
enum TouchNotes {
    /// Notes are capped at this many characters in the UI (I2).
    static let characterLimit = 500
    /// The remaining count shows once this few characters are left.
    static let remainingThreshold = 50

    /// "50 left" from 450 characters on; nil before that.
    static func remainingLabel(forCount count: Int, limit: Int = characterLimit) -> String? {
        let remaining = max(limit - count, 0)
        guard remaining <= remainingThreshold else { return nil }
        return "\(remaining) left"
    }

    /// What a notes field should hold after an edit. `loaded` is the text it
    /// opened with, which can be longer than the limit (a shortcut, a file),
    /// and no edit may cut it. So over the limit only the end of what was just
    /// appended is trimmed; anything else is refused, since a prefix would
    /// push the tail off (#407, #580).
    static func normalizedEdit(
        _ newValue: String, previous: String, loaded: String, limit: Int = characterLimit
    ) -> String {
        let limit = max(limit, loaded.count)
        guard newValue != loaded, newValue.count > limit else { return newValue }
        return newValue.hasPrefix(previous) ? String(newValue.prefix(limit)) : previous
    }
}

struct TouchTimeAndNotesFields<Leading: View>: View {
    @Binding var selectedTimeOfDay: TimeOfDay?
    @Binding var notes: String
    let leading: Leading
    /// The note this field opened with.
    @State private var loadedNotes: String

    init(
        selectedTimeOfDay: Binding<TimeOfDay?>,
        notes: Binding<String>,
        @ViewBuilder leading: () -> Leading
    ) {
        _selectedTimeOfDay = selectedTimeOfDay
        _notes = notes
        _loadedNotes = State(initialValue: notes.wrappedValue)
        self.leading = leading()
    }

    var body: some View {
        Section {
            leading
            Picker("Time of day", selection: $selectedTimeOfDay) {
                Text("None").tag(TimeOfDay?.none)
                ForEach(TimeOfDay.allCases, id: \.self) { time in
                    Text(time.rawValue).tag(TimeOfDay?.some(time))
                }
            }
        }

        Section {
            TextField("What did you talk about?", text: $notes, axis: .vertical)
                .lineLimit(3...)
                .accessibilityLabel("Notes")
                .onChange(of: notes) { previous, newValue in
                    // Only a note that opened over the limit has text to protect.
                    let edit = loadedNotes.count > TouchNotes.characterLimit
                        ? TouchNotes.normalizedEdit(newValue, previous: previous, loaded: loadedNotes)
                        : String(newValue.prefix(TouchNotes.characterLimit))
                    if edit != newValue { notes = edit }
                }
        } header: {
            Text("Notes")
                .font(DS.Typography.sectionLabel)
                .foregroundStyle(DS.Colors.secondaryText)
                .textCase(nil)
        } footer: {
            if let remaining = TouchNotes.remainingLabel(forCount: notes.count) {
                Text(remaining)
                    .font(DS.Typography.meta)
                    .foregroundStyle(DS.Colors.secondaryText)
            }
        }
    }
}

/// The log sheet's header row (P14): a 36 pt stamp, 14 pt, then the name.
/// Edit connection adds the touch's date, read-only (I3).
struct LogSheetHeader: View {
    let person: Person
    var date: Date?

    @Environment(\.showsNicknames) private var showsNicknames
    @ScaledMetric(relativeTo: .body) private var scaledStampWidth: CGFloat = StampSize.row.base

    var body: some View {
        Section {
            HStack(spacing: StampSpacing.toTextInRows) {
                ContactStampView(
                    cnIdentifier: person.cnIdentifier,
                    displayName: person.displayName,
                    avatarColor: person.avatarColor,
                    width: StampSize.row.width(scaled: scaledStampWidth)
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(person.shownName(showsNicknames: showsNicknames))
                        .font(DS.Typography.rowName)
                        .foregroundStyle(DS.Colors.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    if let date {
                        Text(date.shortDisplay())
                            .font(DS.Typography.meta)
                            .foregroundStyle(DS.Colors.secondaryText)
                            .accessibilityLabel("Logged \(date.shortDisplay())")
                    }
                }
            }
            .accessibilityElement(children: .combine)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 4, trailing: 20))
        }
    }
}
