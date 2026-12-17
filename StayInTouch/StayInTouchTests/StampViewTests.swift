//
//  StampViewTests.swift
//  StayInTouchTests
//
//  The stamp (#450, P4): sizes clamp at DESIGN.md's caps, the stamp is
//  hidden from VoiceOver (I57), every avatar color has a muted field whose
//  initials pass 4.5:1 in both modes, and the remove badge reads the full
//  name.
//

import XCTest
import SwiftUI
@testable import StayInTouch

@MainActor
final class StampViewTests: XCTestCase {

    // MARK: - Sizes

    func test_rowStamp_scalesUpToItsCap() {
        XCTAssertEqual(StampSize.row.width(scaled: 36), 36)
        XCTAssertEqual(StampSize.row.width(scaled: 47), 47)
        XCTAssertEqual(StampSize.row.width(scaled: 80), 52)
    }

    func test_detailStamp_scalesUpToItsCap() {
        XCTAssertEqual(StampSize.detail.width(scaled: 64), 64)
        XCTAssertEqual(StampSize.detail.width(scaled: 140), 96)
    }

    func test_fixedStamps_neverGrow() {
        for size in [StampSize.chip, .bulkChip, .picker, .widget, .onboardingHero, .onboardingStep, .onboardingSample] {
            XCTAssertEqual(size.width(scaled: size.base * 3), size.base)
        }
        XCTAssertEqual(StampSize.chip.base, 24)
        XCTAssertEqual(StampSize.bulkChip.base, 36)
        XCTAssertEqual(StampSize.widget.base, 28)
    }

    // MARK: - Perforations

    func test_everyStampSize_getsFiveNotchesAcrossAndSixDown() {
        // DESIGN.md: pitch 0.2 x width, height 1.2 x width. Truncating the
        // floating quotient (4.999999999999999) dropped a notch at 24, 28,
        // 36, 64, 72 and 96 pt.
        for width: CGFloat in [24, 28, 30, 36, 44, 47, 52, 64, 72, 96] {
            let edge = PerforatedEdge(stampWidth: width)
            XCTAssertEqual(PerforatedEdge.notchCount(length: width, pitch: edge.pitch), 5, "across at \(width)")
            XCTAssertEqual(PerforatedEdge.notchCount(length: width * StampView.aspect, pitch: edge.pitch), 6, "down at \(width)")
        }
    }

    func test_notchCount_neverDropsBelowOne() {
        XCTAssertEqual(PerforatedEdge.notchCount(length: 1, pitch: 10), 1)
        XCTAssertEqual(PerforatedEdge.notchCount(length: 10, pitch: 0), 1)
    }

    // MARK: - Fields

    func test_everyAvatarColor_hasItsOwnField() {
        for entry in AvatarColors.entries {
            let key = StampFields.normalizedKey(entry.lightHex)
            XCTAssertTrue(StampFields.fields.contains { $0.key == key }, "No stamp field for \(entry.lightHex)")
        }
        XCTAssertEqual(Set(StampFields.fields.map(\.key)).count, StampFields.fields.count)
    }

    func test_fieldLookup_normalizesHexForms() {
        let coral = StampFields.field(for: "#FF6B6B")
        XCTAssertEqual(StampFields.field(for: "ff6b6b"), coral)
        XCTAssertEqual(StampFields.field(for: "FFFF6B6B"), coral)
        XCTAssertEqual(coral.background.light, "E9C7BE")
    }

    func test_unknownOrMalformedHex_fallsBackToLilac() {
        for hex in ["", "zzzzzz", "#123456", "#12345"] {
            XCTAssertEqual(StampFields.field(for: hex), StampFields.fallback, hex)
        }
        XCTAssertEqual(StampFields.fallback, StampFields.field(for: "#AA96DA"))
    }

    func test_initialsOnEveryField_passAAInBothModes() {
        for (key, field) in StampFields.fields {
            let light = AvatarColors.contrastRatio(field.background.light, field.initials.light)
            let dark = AvatarColors.contrastRatio(field.background.dark, field.initials.dark)
            XCTAssertGreaterThanOrEqual(light, 4.5, "\(key) light initials \(light):1")
            XCTAssertGreaterThanOrEqual(dark, 4.5, "\(key) dark initials \(dark):1")
        }
    }

    // MARK: - Accessibility

    func test_stamp_isHiddenFromAccessibility() {
        // SwiftUI's accessibility tree isn't built in a unit-test host (a
        // probe found no elements even for plain Text), so this pins the
        // flag `StampView.body` applies. I57: the name carries the person.
        XCTAssertTrue(StampView.isHiddenFromAccessibility)
    }

    func test_removeBadge_namesThePersonInFull() {
        XCTAssertEqual(StampRemoveBadge.accessibilityLabel(for: "Kate Bell"), "Remove Kate Bell")
        XCTAssertEqual(StampRemoveBadge.hitSize, 44)
    }
}
