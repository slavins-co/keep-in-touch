//
//  UnsavedChanges.swift
//  KeepInTouch
//
//  P16: editor sheets protect typed input. While a form differs from how it
//  opened, swipe-down is blocked and Cancel asks "Discard changes" or "Keep
//  editing". Each form compares a small `Equatable` draft of its fields
//  against the draft it started with.
//

import SwiftUI

/// The discard dialog's words (P16).
enum UnsavedChangesCopy {
    static let discard = "Discard changes"
    static let keepEditing = "Keep editing"
}

/// The fields of a log, bulk-log or edit-connection form. The date compares
/// by calendar day, since the picker only chooses a day; `nil` when the form
/// has no date (Edit connection, I3).
struct TouchDraft: Equatable {
    var method: TouchMethod
    var notes: String
    var day: Date?
    var timeOfDay: TimeOfDay?

    init(
        method: TouchMethod,
        notes: String,
        date: Date?,
        timeOfDay: TimeOfDay?,
        calendar: Calendar = .current
    ) {
        self.method = method
        self.notes = notes
        self.day = date.map { calendar.startOfDay(for: $0) }
        self.timeOfDay = timeOfDay
    }
}

/// The frequency editor's fields.
struct CadenceDraft: Equatable {
    var name: String
    var frequencyDays: Int
    var warningDays: Int
    var isDefault: Bool
}

/// The group editor's fields. The color compares by its hex, as saved.
struct GroupDraft: Equatable {
    var name: String
    var colorHex: String
}

/// The birthday editor's fields.
struct BirthdayDraft: Equatable {
    var month: Int
    var day: Int
}

/// A Cancel (or Back) button that asks before throwing away changes (P16).
/// Clean, it cancels at once; dirty, it raises the dialog from itself (P8).
struct DiscardGuardedCancelButton: View {
    enum Kind {
        case cancel
        /// A pushed editor's Back, shown in place of the system one while dirty.
        case back
    }

    let isDirty: Bool
    let kind: Kind
    let onCancel: () -> Void

    @State private var showDiscardPrompt: Bool

    /// `confirming` opens with the dialog up (previews).
    init(isDirty: Bool, kind: Kind = .cancel, confirming: Bool = false, onCancel: @escaping () -> Void) {
        self.isDirty = isDirty
        self.kind = kind
        self.onCancel = onCancel
        _showDiscardPrompt = State(initialValue: confirming && isDirty)
    }

    var body: some View {
        Button {
            if isDirty {
                showDiscardPrompt = true
            } else {
                onCancel()
            }
        } label: {
            switch kind {
            case .cancel:
                Text("Cancel")
            case .back:
                Label("Back", systemImage: "chevron.backward")
                    .labelStyle(.iconOnly)
            }
        }
        .accessibilityLabel(kind == .cancel ? "Cancel" : "Back")
        .accessibilityHint(isDirty ? "Asks before discarding your changes" : "")
        .confirmationDialog(
            UnsavedChangesCopy.discard,
            isPresented: $showDiscardPrompt,
            titleVisibility: .hidden
        ) {
            Button(UnsavedChangesCopy.discard, role: .destructive) { onCancel() }
            Button(UnsavedChangesCopy.keepEditing, role: .cancel) {}
        }
    }
}

extension View {
    /// A pushed editor (P20): while dirty, the system Back (and its swipe)
    /// gives way to one that asks first, like Cancel (P16).
    func discardGuardedBack(isPushed: Bool, isDirty: Bool, onDiscard: @escaping () -> Void) -> some View {
        navigationBarBackButtonHidden(isPushed && isDirty)
            .toolbar {
                if isPushed && isDirty {
                    ToolbarItem(placement: .topBarLeading) {
                        DiscardGuardedCancelButton(isDirty: true, kind: .back, onCancel: onDiscard)
                    }
                }
            }
    }
}
