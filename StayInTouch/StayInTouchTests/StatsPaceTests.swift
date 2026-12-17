//
//  StatsPaceTests.swift
//  StayInTouchTests
//
//  Stats words and bar scale (P29): words carry the pace, not status colors;
//  bars span 0-150% of the target.
//

import XCTest
@testable import StayInTouch

final class StatsPaceTests: XCTestCase {
    private func row(_ name: String, days: Int, tracked: Int = 2, expected: Int = 4, actual: Int = 4, ratio: Double?) -> StatsSnapshot.CadenceRow {
        StatsSnapshot.CadenceRow(id: UUID(), name: name, frequencyDays: days, trackedCount: tracked, expected: expected, actual: actual, ratio: ratio)
    }

    func test_words_followTheRoundedPercent() {
        XCTAssertEqual(StatsPace.word(forPercent: 67), "Behind")
        XCTAssertEqual(StatsPace.word(forPercent: 100), "On pace")
        XCTAssertEqual(StatsPace.word(forPercent: 112), "Ahead")
        XCTAssertEqual(StatsPace.percent(forRatio: 0.996), 100)
    }

    func test_barFraction_spansZeroToOneFiftyPercent() {
        XCTAssertEqual(StatsPace.barFraction(forRatio: 0.75), 0.5, accuracy: 0.0001)
        XCTAssertEqual(StatsPace.barFraction(forRatio: 1.5), 1, accuracy: 0.0001)
        XCTAssertEqual(StatsPace.barFraction(forRatio: 3), 1, accuracy: 0.0001)
        XCTAssertEqual(StatsPace.targetFraction, 1 / 1.5, accuracy: 0.0001)
    }

    func test_footer_explainsRowsTheRangeCantMeasure() {
        let rows = [
            row("Weekly", days: 7, ratio: 1.1),
            row("Quarterly", days: 90, ratio: nil),
        ]
        XCTAssertEqual(StatsPace.footer(for: rows, range: .days30), "Quarterly needs the 90-day range.")
    }

    func test_footer_pluralAndLongerThanNinety() {
        let rows = [
            row("Quarterly", days: 90, ratio: nil),
            row("Yearly", days: 365, ratio: nil),
        ]
        XCTAssertEqual(StatsPace.footer(for: rows, range: .days30), "Quarterly and Yearly need a longer range.")
        XCTAssertEqual(StatsPace.footer(for: [row("Yearly", days: 365, ratio: nil)], range: .days90), "Yearly needs a longer range than 90 days.")
    }

    func test_footer_ignoresRowsWithNobodyTracked() {
        let rows = [row("Quarterly", days: 90, tracked: 0, expected: 0, actual: 0, ratio: nil)]
        XCTAssertNil(StatsPace.footer(for: rows, range: .days30))
    }

    func test_methodFooter_inflects() {
        XCTAssertEqual(StatsPace.methodFooter(total: 1, range: .days30), "1 connection in the last 30 days.")
        XCTAssertEqual(StatsPace.methodFooter(total: 55, range: .days90), "55 connections in the last 90 days.")
    }
}
