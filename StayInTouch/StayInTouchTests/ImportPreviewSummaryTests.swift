//
//  ImportPreviewSummaryTests.swift
//  StayInTouchTests
//
//  The Import preview's summary copy (P25): "connections" for touch events,
//  inflected counts, and only the skipped line flagged for attention.
//

import XCTest
@testable import StayInTouch

final class ImportPreviewSummaryTests: XCTestCase {
    private func preview(
        cadences: Int = 0,
        skipped: Int = 0,
        events: Int = 0,
        newEvents: Int = 0
    ) -> ImportPreview {
        let newCadences = (0..<cadences).map {
            ExportCadence(id: UUID(), name: "C\($0)", frequencyDays: 30, warningDays: 3, colorHex: nil, sortOrder: $0, isDefault: false)
        }
        return ImportPreview(
            newPeople: [], updatedPeople: [], skippedCount: skipped,
            touchEventCount: events, newTouchEventCount: newEvents,
            newCadences: newCadences, newGroups: [],
            cadenceIdMap: [:], groupIdMap: [:], remappedIds: [:], ambiguousPeople: []
        )
    }

    func test_touchEvents_readAsConnections() {
        let lines = ImportPreviewSummary.lines(for: preview(cadences: 1, events: 42, newEvents: 30))
        XCTAssertTrue(lines.contains { $0.text == "30 new connections will be imported (12 already here)" })
        XCTAssertFalse(lines.contains { $0.text.contains("activit") })
    }

    func test_counts_inflect() {
        XCTAssertEqual(ImportPreviewSummary.lines(for: preview(cadences: 1)).first?.text, "1 new frequency will be created")
        XCTAssertEqual(ImportPreviewSummary.lines(for: preview(cadences: 2)).first?.text, "2 new frequencies will be created")
        let one = ImportPreviewSummary.lines(for: preview(cadences: 1, events: 1, newEvents: 1))
        XCTAssertTrue(one.contains { $0.text == "1 connection will be imported" })
    }

    /// A changed frequency moves due dates, so the preview says so (#547).
    func test_updatedFrequenciesAndGroups_areAnnounced() {
        var changed = preview()
        XCTAssertTrue(changed.isEmpty)
        changed.updatedCadences = [
            ExportCadence(id: UUID(), name: "Monthly", frequencyDays: 45, warningDays: 3, colorHex: nil, sortOrder: 0, isDefault: true)
        ]
        changed.updatedGroups = [
            ExportGroup(id: UUID(), name: "Work", colorHex: "#112233", sortOrder: 0),
            ExportGroup(id: UUID(), name: "Family", colorHex: "#445566", sortOrder: 1)
        ]

        XCTAssertFalse(changed.isEmpty)
        XCTAssertEqual(ImportPreviewSummary.lines(for: changed).map(\.text), [
            "1 frequency will be updated", "2 groups will be updated"
        ])
    }

    func test_onlySkippedLine_needsAttention() {
        let lines = ImportPreviewSummary.lines(for: preview(cadences: 1, skipped: 3, events: 5, newEvents: 5))
        XCTAssertEqual(lines.filter(\.needsAttention).map(\.text), ["3 invalid entries will be skipped"])
    }

    func test_allEventsPresent_saysSoWithoutACount() {
        let lines = ImportPreviewSummary.lines(for: preview(cadences: 1, events: 4, newEvents: 0))
        XCTAssertTrue(lines.contains { $0.text == "Every connection is already here" })
    }
}
