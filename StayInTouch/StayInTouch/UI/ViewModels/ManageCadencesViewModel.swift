//
//  ManageCadencesViewModel.swift
//  KeepInTouch
//
//  Created by Codex on 2/3/26.
//

import Combine
import Foundation

@MainActor
final class ManageCadencesViewModel: ObservableObject, ViewModelErrorHandling {
    @Published private(set) var cadences: [Cadence] = []
    @Published private(set) var countsByCadence: [UUID: Int] = [:]

    private let cadenceRepository: CadenceRepository
    private let personRepository: PersonRepository

    init(
        cadenceRepository: CadenceRepository = AppDependencies.shared.cadenceRepository,
        personRepository: PersonRepository = AppDependencies.shared.personRepository
    ) {
        self.cadenceRepository = cadenceRepository
        self.personRepository = personRepository
        load()
    }

    convenience init(dependencies: AppDependencies) {
        self.init(
            cadenceRepository: dependencies.cadenceRepository,
            personRepository: dependencies.personRepository
        )
    }

    func load() {
        cadences = cadenceRepository.fetchAll().sorted(by: Cadence.displayOrder)

        let people = personRepository.fetchTracked(includePaused: true)
        var counts: [UUID: Int] = [:]
        for person in people {
            let cadenceId = person.cadenceId
            counts[cadenceId, default: 0] += 1
        }
        countsByCadence = counts
    }

    func save(_ cadence: Cadence, makeDefault: Bool) {
        var updated = cadence
        updated.modifiedAt = Date()

        if makeDefault {
            let all = cadenceRepository.fetchAll()
            for existing in all where existing.id != updated.id && existing.isDefault {
                // `modifiedAt` stays: nobody edited this one, and an import
                // reads a moved date as an edit (#547).
                var cleared = existing
                cleared.isDefault = false
                handleRepositoryWrite("ManageCadencesViewModel.save.clearDefault", fallback: .saveFailed("ManageCadences")) {
                    try cadenceRepository.save(cleared)
                }
            }
            updated.isDefault = true
        }

        handleRepositoryWrite("ManageCadencesViewModel.save", fallback: .saveFailed("ManageCadences")) {
            try cadenceRepository.save(updated)
        }
        load()
        postChange()
    }

    func delete(cadence: Cadence) {
        // The badged default can't be deleted (I9). Other seeded frequencies
        // still carry `isDefault`, but they are deletable like any other.
        guard canDelete(cadence), let fallback = defaultCadence() else { return }
        // Reassign any remaining people to the default before deleting.
        // If that didn't save, keep the frequency: without it they'd never come due.
        guard movePeople(from: cadence, to: fallback) else { return }
        handleRepositoryWrite("ManageCadencesViewModel.delete", fallback: .deleteFailed("ManageCadences")) {
            try cadenceRepository.delete(id: cadence.id)
        }
        load()
        postChange()
    }

    /// Home and the reminders work out who is due from the frequencies (#579).
    private func postChange() {
        NotificationCenter.default.post(name: .personDidChange, object: nil)
    }

    /// False when the move didn't save (the error toast is already up).
    @discardableResult
    func movePeople(from cadence: Cadence, to defaultCadence: Cadence) -> Bool {
        let people = personRepository.fetchByCadence(id: cadence.id, includePaused: true)
        guard !people.isEmpty else { return true }
        let now = Date()
        let updatedPeople = people.map { person -> Person in
            var updated = person
            updated.cadenceId = defaultCadence.id
            updated.cadenceAddedAt = now
            updated.modifiedAt = now
            return updated
        }
        return handleRepositoryWrite("ManageCadencesViewModel.movePeople", fallback: .saveFailed("ManageCadences")) {
            try personRepository.batchSave(updatedPeople)
        } != nil
    }

    /// The frequency the app falls back to (`Cadence.effectiveDefault`).
    func defaultCadence() -> Cadence? {
        Cadence.effectiveDefault(in: cadences)
    }

    /// "Default" marks only the frequency the app actually falls back to: the
    /// first in display order, flagged or not (I9, I28; #442, #468).
    func showsDefaultBadge(for cadence: Cadence) -> Bool {
        defaultCadence()?.id == cadence.id
    }

    /// Delete is blocked only for the badged default, so the guard and the
    /// badge never disagree.
    func canDelete(_ cadence: Cadence) -> Bool {
        !showsDefaultBadge(for: cadence)
    }

    /// "Every 30 days, 1 person", inflected (#442, P28).
    func summary(for cadence: Cadence) -> String {
        let people = countsByCadence[cadence.id, default: 0]
        return String.inflected("Every ^[\(cadence.frequencyDays) day](inflect: true), ^[\(people) person](inflect: true)")
    }
}
