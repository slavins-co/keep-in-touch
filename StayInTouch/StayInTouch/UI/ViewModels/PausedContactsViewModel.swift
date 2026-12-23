//
//  PausedContactsViewModel.swift
//  KeepInTouch
//
//  Created by Codex on 2/3/26.
//

import Combine
import Foundation

@MainActor
final class PausedContactsViewModel: ObservableObject, ViewModelErrorHandling {
    @Published private(set) var people: [Person] = []

    private let personRepository: PersonRepository

    init(personRepository: PersonRepository = AppDependencies.shared.personRepository) {
        self.personRepository = personRepository
        load()
    }

    convenience init(dependencies: AppDependencies) {
        self.init(personRepository: dependencies.personRepository)
    }

    func load() {
        people = personRepository.fetchTracked(includePaused: true)
            .filter { $0.isPaused }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    func resume(_ person: Person, lastTouchAt: Date?) {
        var updated = personRepository.latest(person)
        updated.isPaused = false
        if let lastTouchAt {
            updated.lastTouchAt = lastTouchAt
        }
        updated.modifiedAt = Date()
        handleWrite("PausedContactsViewModel.resume", fallback: .saveFailed("PausedContacts")) {
            try personRepository.save(updated)
        }
        NotificationCenter.default.post(name: .personDidChange, object: updated.id)
    }

    func resume(_ people: [Person], lastTouchAt: Date?) {
        for person in people {
            resume(person, lastTouchAt: lastTouchAt)
        }
        load()
    }
}
