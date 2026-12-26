//
//  DefaultDataSeederTests.swift
//  KeepInTouchTests
//
//  Created by Codex on 2/2/26.
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class DefaultDataSeederTests: XCTestCase {
    func testSeedCreatesDefaultCadencesGroupsAndSettings() throws {
        let testStack = CoreDataTestStack()
        let context = testStack.container.viewContext

        let seeder = DefaultDataSeeder(context: context)
        try seeder.seedIfNeeded()

        let cadenceRepo = CoreDataCadenceRepository(context: context)
        let groupRepo = CoreDataGroupRepository(context: context)
        let settingsRepo = CoreDataAppSettingsRepository(context: context)

        let cadences = cadenceRepo.fetchAll()
        let groups = groupRepo.fetchAll()
        let settings = settingsRepo.fetch()

        XCTAssertEqual(cadences.count, 4)
        XCTAssertEqual(groups.count, 4)
        XCTAssertNotNil(settings)
        XCTAssertEqual(settings?.id, AppSettings.singletonId)
    }

    /// Seeding runs at every launch, and an emptied list looked like a new
    /// install (#589).
    func testDeletedStarterGroups_stayDeletedAtTheNextLaunch() throws {
        let context = CoreDataTestStack().container.viewContext
        try DefaultDataSeeder(context: context).seedIfNeeded()
        let groups = CoreDataGroupRepository(context: context)
        for group in groups.fetchAll() { try groups.delete(id: group.id) }

        try DefaultDataSeeder(context: context).seedIfNeeded()

        XCTAssertEqual(groups.fetchAll().map(\.name), [])
    }

    /// The first launch couldn't save the starters, but a later settings
    /// change did save.
    func testAStoreWithOnlySettings_getsAllTheStarters() throws {
        let context = CoreDataTestStack().container.viewContext
        try CoreDataAppSettingsRepository(context: context).save(AppSettingsDefaults.defaultSettings())

        try DefaultDataSeeder(context: context).seedIfNeeded()

        XCTAssertEqual(CoreDataCadenceRepository(context: context).fetchAll().count, 4)
        XCTAssertEqual(CoreDataGroupRepository(context: context).fetchAll().count, 4)
    }
}
