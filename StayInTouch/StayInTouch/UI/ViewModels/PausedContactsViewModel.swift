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
    private let touchEventRepository: TouchEventRepository

    init(
        personRepository: PersonRepository = AppDependencies.shared.personRepository,
        touchEventRepository: TouchEventRepository = AppDependencies.shared.touchEventRepository
    ) {
        self.personRepository = personRepository
        self.touchEventRepository = touchEventRepository
        load()
    }

    convenience init(dependencies: AppDependencies) {
        self.init(
            personRepository: dependencies.personRepository,
            touchEventRepository: dependencies.touchEventRepository
        )
    }

    func load() {
        people = personRepository.fetchTracked(includePaused: true)
            .filter { $0.isPaused }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    func resume(_ person: Person, lastTouchAt: Date?) {
        let (updated, touch) = ResumeTracking.resumed(personRepository.latest(person), lastTouchAt: lastTouchAt)
        let saved: Void? = handleWrite("PausedContactsViewModel.resume", fallback: .saveFailed("PausedContacts")) {
            if let touch { try touchEventRepository.save(touch) }
            do {
                try personRepository.save(updated)
            } catch {
                // Still paused, so a retry must not find this connection.
                if let touch { try? touchEventRepository.delete(id: touch.id) }
                throw error
            }
        }
        guard saved != nil else { return }
        NotificationCenter.default.post(name: .personDidChange, object: updated.id)
    }

    func resume(_ people: [Person], lastTouchAt: Date?) {
        for person in people {
            resume(person, lastTouchAt: lastTouchAt)
        }
        load()
    }
}
