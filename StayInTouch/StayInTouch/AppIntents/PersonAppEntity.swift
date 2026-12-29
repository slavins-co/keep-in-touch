//
//  PersonAppEntity.swift
//  KeepInTouch
//
//  AppEntity + EntityQuery that bridges Person from the domain layer
//  into App Intents / Shortcuts / Siri.
//
//  Surface area is intentionally minimal — only fields users can act on
//  inside a Shortcut. Phone/email are deliberately omitted to keep them
//  out of any donation graph.
//

import AppIntents
import Foundation

struct PersonAppEntity: AppEntity, Identifiable {
    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Contact")
    }

    static let defaultQuery = PersonAppEntityQuery()

    let id: UUID
    let displayName: String
    let nickname: String?
    let lastTouchAt: Date?
    /// Title shown in Siri/Shortcuts. Resolved at init so `displayRepresentation` never reads defaults.
    let shownName: String
    /// Off for the names iOS keeps: "Last touch 1 minute ago" would still say so
    /// a week later. On where the person is looked up at that moment.
    var showsLastTouch = true

    nonisolated(unsafe) private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter
    }()

    var displayRepresentation: DisplayRepresentation {
        let subtitle: LocalizedStringResource?
        if !showsLastTouch {
            // The other name tells two people called Mike apart.
            subtitle = otherNames.first.map { "\($0)" }
        } else if let lastTouchAt {
            let relative = Self.relativeFormatter.localizedString(for: lastTouchAt, relativeTo: Date())
            subtitle = "Last touch \(relative)"
        } else {
            subtitle = "No touches yet"
        }
        return DisplayRepresentation(
            title: "\(shownName)",
            subtitle: subtitle,
            synonyms: otherNames.map { "\($0)" }
        )
    }

    /// The name that isn't shown, so Siri knows someone by nickname and by full
    /// name whichever the app displays.
    var otherNames: [String] {
        [displayName, nickname].compactMap { $0 }.filter { !$0.isEmpty && $0 != shownName }
    }

    init(id: UUID, displayName: String, nickname: String?, lastTouchAt: Date?, shownName: String? = nil) {
        self.id = id
        self.shownName = shownName ?? displayName
        self.displayName = displayName
        self.nickname = nickname
        self.lastTouchAt = lastTouchAt
    }

    init(person: Person, showsNicknames: Bool = NicknameDisplayStore().showsNicknames) {
        self.init(
            id: person.id,
            displayName: person.displayName,
            nickname: person.displayNickname,
            lastTouchAt: person.lastTouchAt,
            shownName: person.shownName(showsNicknames: showsNicknames)
        )
    }
}

struct PersonAppEntityQuery: EntityQuery, EntityStringQuery {
    // Stale ids (saved-shortcut snapshots that no longer resolve) get a
    // **tombstone** entity — same id, displayName flagging the contact
    // is gone. We can't return [] (Apple's documented "omit") because
    // the framework reacts to a missing required-parameter value by
    // showing the standard contact picker with no explanation of why.
    // QA on PR #305 confirmed that picker behavior is confusing.
    //
    // With a tombstone present, the framework proceeds to `perform()`,
    // where each intent's `repository.fetch(id: person.id) == nil`
    // guard fires and surfaces a clear "no longer in Keep In Touch"
    // error dialog. Bonus: the Shortcut editor row also shows the
    // tombstone label, so users can spot the staleness without running.
    static let staleDisplayName = "(no longer in Keep In Touch)"

    func entities(for identifiers: [PersonAppEntity.ID]) async throws -> [PersonAppEntity] {
        let repository = IntentContainer.current.dependencies.personRepository
        return identifiers.map { id -> PersonAppEntity in
            if let person = repository.fetch(id: id) {
                return PersonAppEntity(person: person)
            }
            return PersonAppEntity(
                id: id,
                displayName: Self.staleDisplayName,
                nickname: nil,
                lastTouchAt: nil
            )
        }
    }

    func entities(matching string: String) async throws -> [PersonAppEntity] {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let repository = IntentContainer.current.dependencies.personRepository
        let matches = repository.searchByName(trimmed, includePaused: true)
        return matches.map { PersonAppEntity(person: $0) }
    }

    /// These are the only people Siri recognizes in a phrase, so the list has
    /// to be everyone. Apple allows 1,000 phrases per app, names filled in, and
    /// three of ours carry a name. It doesn't say whether a second name counts
    /// too, so this assumes it does: 150 people, two names each, is 900.
    static let suggestedEntitiesLimit = 150

    func suggestedEntities() async throws -> [PersonAppEntity] {
        let repository = IntentContainer.current.dependencies.personRepository
        let tracked = repository.fetchTracked(includePaused: true)
        let topRecent = tracked
            .sorted { ($0.lastTouchAt ?? .distantPast) > ($1.lastTouchAt ?? .distantPast) }
            .prefix(Self.suggestedEntitiesLimit)
        return topRecent.map { person in
            var entity = PersonAppEntity(person: person)
            entity.showsLastTouch = false
            return entity
        }
    }
}
