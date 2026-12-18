//
//  GetDueSoonContactsIntent.swift
//  KeepInTouch
//
//  Returns contacts inside the user's "due soon" window — the cadence's
//  `warningDays` zone before breach. Classification matches the Home tab's
//  Due Soon section so Shortcut output stays consistent with the app UI.
//
//  Intentionally does NOT conform to ProvidesDialog — see header in
//  GetOverdueContactsIntent.swift for the rationale.
//

import AppIntents
import Foundation

struct GetDueSoonContactsIntent: AppIntent {
    static var title: LocalizedStringResource { "Get Due-Soon Contacts" }
    static var description: IntentDescription {
        IntentDescription(
            "Returns your contacts who are due soon — inside the warning window before they go overdue.",
            categoryName: "Queries"
        )
    }

    static var supportedModes: IntentModes { .background }

    /// Names and overdue lists stay on this iPhone: require unlock before Siri or a shortcut touches them (#384).
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }

    static var parameterSummary: some ParameterSummary {
        Summary("Get due-soon contacts")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<[PersonAppEntity]> {
        let dueSoon = IntentActions().dueSoonContacts()
        let entities = dueSoon.map { PersonAppEntity(person: $0) }
        return .result(value: entities)
    }
}
