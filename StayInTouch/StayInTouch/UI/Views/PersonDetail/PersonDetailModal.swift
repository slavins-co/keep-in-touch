//
//  PersonDetailModal.swift
//  KeepInTouch
//

import SwiftUI

// MARK: - Sheet presentations

enum PersonDetailSheet: Identifiable {
    case logTouch
    case editTouch(TouchEvent)
    case changeCadence
    case manageGroups
    case resumeDatePicker
    case reminderTimePicker
    case snoozeDatePicker
    case customDueDatePicker
    case birthdayEditor
    case paywall(source: String)

    var id: String {
        switch self {
        case .logTouch: return "logTouch"
        case .editTouch(let t): return "editTouch-\(t.id)"
        case .changeCadence: return "changeCadence"
        case .manageGroups: return "manageGroups"
        case .resumeDatePicker: return "resumeDatePicker"
        case .reminderTimePicker: return "reminderTimePicker"
        case .snoozeDatePicker: return "snoozeDatePicker"
        case .customDueDatePicker: return "customDueDatePicker"
        case .birthdayEditor: return "birthdayEditor"
        case .paywall(let source): return "paywall-\(source)"
        }
    }
}

// MARK: - Alert presentations

enum PersonDetailAlert: Identifiable, Equatable {
    case resumePrompt
    case deleteConfirm(TouchEvent)
    case removeConfirm
    case removeFailed

    var id: String {
        switch self {
        case .resumePrompt: return "resumePrompt"
        case .deleteConfirm(let t): return "deleteConfirm-\(t.id)"
        case .removeConfirm: return "removeConfirm"
        case .removeFailed: return "removeFailed"
        }
    }

    /// Resume and the two deletes confirm with a dialog; a failure explains
    /// itself with an alert (#453, P8).
    var isDialog: Bool {
        switch self {
        case .resumePrompt, .deleteConfirm, .removeConfirm: return true
        case .removeFailed: return false
        }
    }

    /// The consequence as the title; Remove names the person (P21).
    func title(personName: String) -> String {
        switch self {
        case .resumePrompt: return ResumeChoice.promptTitle
        case .deleteConfirm: return "Delete this connection?"
        case .removeConfirm: return "Remove \(personName)?"
        case .removeFailed: return "Couldn't remove contact"
        }
    }
}

// MARK: - Settings actions

enum PersonSettingsAction {
    case changeCadence
    case manageGroups
    case resumePrompt
    case removeConfirm
    case reminderTimePicker
    case snoozeDatePicker(initialDate: Date)
    case customDueDatePicker(initialDate: Date)
    case birthdayEditor
    case requestPause
    /// A locked (Pro) row was tapped by a non-Pro user — present the paywall.
    case requestPaywall(source: String)
}

// MARK: - Presentation helpers

extension View {
    /// Presents a person-detail prompt driven by one optional: a
    /// confirmation dialog for choices, an alert for a failure. Used by both
    /// the detail screen and its Contact Settings sheet, each with its own state.
    func detailPrompts<Actions: View, Message: View>(
        _ prompt: Binding<PersonDetailAlert?>,
        title: @escaping (PersonDetailAlert) -> String,
        @ViewBuilder actions: @escaping (PersonDetailAlert) -> Actions,
        @ViewBuilder message: @escaping (PersonDetailAlert) -> Message
    ) -> some View {
        let current = prompt.wrappedValue
        return self
            .confirmationDialog(
                current.map(title) ?? "",
                isPresented: Binding(
                    get: { prompt.wrappedValue?.isDialog == true },
                    set: { if !$0, prompt.wrappedValue?.isDialog == true { prompt.wrappedValue = nil } }
                ),
                titleVisibility: .visible,
                presenting: current,
                actions: actions,
                message: message
            )
            .alert(
                current.map(title) ?? "",
                isPresented: Binding(
                    get: { prompt.wrappedValue?.isDialog == false },
                    set: { if !$0, prompt.wrappedValue?.isDialog == false { prompt.wrappedValue = nil } }
                ),
                presenting: current,
                actions: actions,
                message: message
            )
    }

    /// Pins the detail's primary action to the bottom edge: a system bar with
    /// the scroll edge effect, no custom background.
    func personDetailBottomBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        safeAreaBar(edge: .bottom) { bar() }
    }
}
