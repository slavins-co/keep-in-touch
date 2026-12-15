//
//  TouchMethodAppEnum.swift
//  KeepInTouch
//
//  AppEnum conformance for the existing TouchMethod value type so it
//  appears as a typed picker in the Shortcuts editor and Siri.
//

import AppIntents

extension TouchMethod: AppEnum {
    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Connection Method")
    }

    static var caseDisplayRepresentations: [TouchMethod: DisplayRepresentation] {
        [
            .text: DisplayRepresentation(title: "Text"),
            .call: DisplayRepresentation(title: "Call"),
            .irl: DisplayRepresentation(title: "In Person"),
            .email: DisplayRepresentation(title: "Email"),
            .facetime: DisplayRepresentation(title: "FaceTime"),
            .other: DisplayRepresentation(title: "Other"),
        ]
    }

    /// Noun phrase with its article, used in spoken dialog ("Logged an email
    /// with Mom"). Lives next to the AppEnum case mapping so any Siri /
    /// Shortcuts / dialog phrasing has a single source of truth; the article
    /// is part of the phrase so "a email" cannot happen.
    var loggedPhrase: String {
        switch self {
        case .text: return "a text"
        case .call: return "a call"
        case .irl: return "time in person"
        case .email: return "an email"
        case .facetime: return "a FaceTime call"
        case .other: return "a connection"
        }
    }
}
