//
//  ResumeChoice.swift
//  KeepInTouch
//
//  The three answers to "When did you last connect?" when tracking resumes
//  (I12). Person detail and Paused contacts both offer exactly these, in a
//  confirmation dialog with Cancel (#453, P8).
//

import Foundation

enum ResumeChoice: String, CaseIterable, Identifiable {
    /// Logs a touch today and resumes.
    case today
    /// Opens a date picker, then logs a touch on that date and resumes.
    case pickDate
    /// Resumes without logging a touch.
    case skip

    static let promptTitle = "When did you last connect?"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "Today"
        case .pickDate: return "Pick a date"
        case .skip: return "Skip"
        }
    }
}
