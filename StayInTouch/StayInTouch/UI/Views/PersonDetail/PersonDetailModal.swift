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

    var title: String {
        switch self {
        case .resumePrompt: return "Resume tracking?"
        case .deleteConfirm: return "Delete connection?"
        case .removeConfirm: return "Remove contact?"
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
    /// Presents a person-detail alert driven by one optional. Used by both the
    /// detail screen and its Contact Settings sheet, each with its own state.
    func detailAlert<Actions: View>(
        _ alert: Binding<PersonDetailAlert?>,
        @ViewBuilder actions: @escaping (PersonDetailAlert) -> Actions,
        message: @escaping (PersonDetailAlert) -> Text
    ) -> some View {
        self.alert(
            alert.wrappedValue?.title ?? "",
            isPresented: Binding(
                get: { alert.wrappedValue != nil },
                set: { if !$0 { alert.wrappedValue = nil } }
            ),
            presenting: alert.wrappedValue,
            actions: actions,
            message: message
        )
    }

    /// Pins the detail's primary action to the bottom edge. On iOS 26+ this is
    /// a system bar with the scroll edge effect (no custom background); earlier
    /// releases get the standard bar material behind it.
    @ViewBuilder
    func personDetailBottomBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: .bottom) { bar() }
        } else {
            safeAreaInset(edge: .bottom) { bar().background(.bar) }
        }
    }
}
