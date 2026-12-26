//
//  BirthdayEditorSheet.swift
//  KeepInTouch
//
//  Created by Claude on 3/1/26.
//

import SwiftUI

/// What clearing the birthday saved in the app does (#581).
enum ClearBirthdayAction: String {
    case remove = "Remove birthday"
    case useContacts = "Use Contacts birthday"
}

/// Month and day. Pushed inside the Contact Settings sheet (P20, `isPushed`),
/// or a sheet of its own from the detail's birthday line.
struct BirthdayEditorSheet: View {
    let birthday: Birthday?
    let isPushed: Bool
    /// Nil leaves the button out.
    let clearAction: ClearBirthdayAction?
    let onSave: (Birthday) -> Void
    let onClear: () -> Void

    @State private var selectedMonth: Int
    @State private var selectedDay: Int
    @Environment(\.dismiss) private var dismiss
    /// How the form opened (P16).
    private let startingDraft: BirthdayDraft

    init(
        birthday: Birthday?,
        isPushed: Bool = false,
        clearAction: ClearBirthdayAction?,
        onSave: @escaping (Birthday) -> Void,
        onClear: @escaping () -> Void
    ) {
        self.birthday = birthday
        self.isPushed = isPushed
        self.clearAction = clearAction
        self.onSave = onSave
        self.onClear = onClear
        let start = Self.startingDraft(birthday: birthday, now: Date())
        startingDraft = start
        _selectedMonth = State(initialValue: start.month)
        _selectedDay = State(initialValue: start.day)
    }

    /// The saved birthday, or today when there is none.
    static func startingDraft(birthday: Birthday?, now: Date, calendar: Calendar = .current) -> BirthdayDraft {
        BirthdayDraft(
            month: birthday?.month ?? calendar.component(.month, from: now),
            day: birthday?.day ?? calendar.component(.day, from: now)
        )
    }

    /// A changed month or day (P16).
    private var isDirty: Bool {
        BirthdayDraft(month: selectedMonth, day: selectedDay) != startingDraft
    }

    var body: some View {
        if isPushed {
            editor
        } else {
            NavigationStack {
                editor
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            DiscardGuardedCancelButton(isDirty: isDirty) { dismiss() }
                        }
                    }
            }
            .presentationDetents([.medium])
        }
    }

    private var editor: some View {
        Form {
            Picker("Month", selection: $selectedMonth) {
                ForEach(1...12, id: \.self) { month in
                    Text(Self.monthNames[month - 1]).tag(month)
                }
            }

            Picker("Day", selection: $selectedDay) {
                ForEach(1...daysInMonth, id: \.self) { day in
                    Text("\(day)").tag(day)
                }
            }
            .onChange(of: selectedMonth) {
                let maxDay = daysInMonth
                if selectedDay > maxDay {
                    selectedDay = maxDay
                }
            }

            if let clearAction {
                Button(clearAction.rawValue, role: clearAction == .remove ? .destructive : nil) {
                    onClear()
                }
            }
        }
        // Pushed, this holds the Contact Settings sheet in place too.
        .interactiveDismissDisabled(isDirty)
        .discardGuardedBack(isPushed: isPushed, isDirty: isDirty) { dismiss() }
        .navigationTitle("Birthday")
        .navigationBarTitleDisplayMode(.inline)
        .tint(DS.Colors.ink)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    onSave(Birthday(month: selectedMonth, day: selectedDay, year: nil))
                }
            }
        }
    }

    private var daysInMonth: Int {
        var components = DateComponents()
        components.month = selectedMonth
        components.year = 2024 // leap year so Feb gets 29
        guard let date = Calendar.current.date(from: components),
              let range = Calendar.current.range(of: .day, in: .month, for: date) else {
            return 31
        }
        return range.count
    }

    private static let monthNames: [String] = {
        let formatter = DateFormatter()
        return formatter.monthSymbols
    }()
}
