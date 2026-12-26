//
//  PhoneNormalizerTests.swift
//  KeepInTouchTests
//

import XCTest
@testable import StayInTouch

@MainActor
final class PhoneNormalizerTests: XCTestCase {
    func testStripsFormattingFromUSNumberWithPlus() {
        XCTAssertEqual(
            PhoneNormalizer.normalize("+1 (415) 555-1212", defaultRegion: "US"),
            "14155551212"
        )
    }

    func testPrependsUSDialingCodeWhenMissing() {
        XCTAssertEqual(
            PhoneNormalizer.normalize("(415) 555-1212", defaultRegion: "US"),
            "14155551212"
        )
    }

    func testTrustsExplicitCountryCodeOverDefaultRegion() {
        // UK number with +44 should be preserved even when caller's region is US.
        XCTAssertEqual(
            PhoneNormalizer.normalize("+44 20 7946 0958", defaultRegion: "US"),
            "442079460958"
        )
    }

    func testPrependsUKDialingCodeWhenRegionIsGB() {
        XCTAssertEqual(
            PhoneNormalizer.normalize("020 7946 0958", defaultRegion: "GB"),
            "442079460958"
        )
    }

    func testReturnsNilForEmptyInput() {
        XCTAssertNil(PhoneNormalizer.normalize("", defaultRegion: "US"))
        XCTAssertNil(PhoneNormalizer.normalize("   ", defaultRegion: "US"))
    }

    func testReturnsNilForNonNumericInput() {
        XCTAssertNil(PhoneNormalizer.normalize("hello", defaultRegion: "US"))
    }

    func testIdempotentOnAlreadyNormalizedDigitsWithPlus() {
        // "+14155551212" → "14155551212" → already a plain digits result.
        let once = PhoneNormalizer.normalize("+14155551212", defaultRegion: "US")
        XCTAssertEqual(once, "14155551212")
        let twice = PhoneNormalizer.normalize("+" + (once ?? ""), defaultRegion: "US")
        XCTAssertEqual(twice, "14155551212")
    }

    func testUnknownRegionReturnsDigitsWithoutCountryCode() {
        // ZZ is not a real region; we fall through and return digits only.
        XCTAssertEqual(
            PhoneNormalizer.normalize("5551212", defaultRegion: "ZZ"),
            "5551212"
        )
    }

    func testNilDefaultRegionReturnsDigitsOnly() {
        XCTAssertEqual(
            PhoneNormalizer.normalize("5551212", defaultRegion: nil),
            "5551212"
        )
    }

    // MARK: - Numbers saved without "+" (#585)

    func testNumbersSavedTheUsualWayGetOneCountryCode() {
        let table: [(raw: String, region: String, expected: String)] = [
            ("1 (415) 555-1212", "US", "14155551212"),
            ("011 44 7911 123456", "US", "447911123456"),
            ("07911 123456", "GB", "447911123456"),
            ("+44 (0)7911 123456", "GB", "447911123456"),
            ("0044 7911 123456", "GB", "447911123456"),
            ("0044 (0)7911 123456", "GB", "447911123456"),
            ("0151 23456789", "DE", "4915123456789"),
            ("06 12 34 56 78", "FR", "33612345678"),
            ("0412 345 678", "AU", "61412345678"),
            ("0011 44 7911 123456", "AU", "447911123456"),
            ("010 44 7911 123456", "JP", "447911123456"),
            ("090 1234 5678", "JP", "819012345678"),
        ]
        for (raw, region, expected) in table {
            XCTAssertEqual(PhoneNormalizer.normalize(raw, defaultRegion: region), expected, "\(raw) in \(region)")
        }
    }

    func testItalyKeepsItsLeadingZero() {
        XCTAssertEqual(PhoneNormalizer.normalize("06 1234 5678", defaultRegion: "IT"), "390612345678")
        XCTAssertEqual(PhoneNormalizer.normalize("+39 (0)6 1234 5678", defaultRegion: "GB"), "390612345678")
    }
}
