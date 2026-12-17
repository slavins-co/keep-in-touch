//
//  CadencePerformanceChart.swift
//  KeepInTouch
//
//  "Pace by frequency" (P29): one list section, no cards. Per frequency the
//  name, an ink bar on a neutral track with a hairline at the target, the
//  percentage in tabular digits and a word in `text`. No status color.
//  Frequencies the range can't measure show their name in `secondaryText`
//  and the section footer says why.
//

import SwiftUI

struct CadencePerformanceChart: View {
    let rows: [StatsSnapshot.CadenceRow]
    let range: StatsRange

    var body: some View {
        Section {
            if rows.isEmpty {
                Text("No frequencies yet.")
                    .foregroundStyle(DS.Colors.secondaryText)
            } else {
                ForEach(rows) { row in
                    PaceRow(row: row)
                }
            }
        } header: {
            Text("Pace by frequency")
        } footer: {
            if let footer = StatsPace.footer(for: rows, range: range) {
                Text(footer)
                    .foregroundStyle(DS.Colors.secondaryText)
            }
        }
    }
}

private struct PaceRow: View {
    let row: StatsSnapshot.CadenceRow

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if let ratio = row.ratio, row.expected > 0 {
            measured(ratio: ratio)
        } else {
            unmeasured
        }
    }

    private func measured(ratio: Double) -> some View {
        let percent = StatsPace.percent(forRatio: ratio)
        let word = StatsPace.word(forPercent: percent)
        let fraction = StatsPace.barFraction(forRatio: ratio)
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            if dynamicTypeSize.isAccessibilitySize {
                Text(verbatim: row.name)
                PaceBar(fraction: fraction, target: StatsPace.targetFraction)
                Text("\(word), \(percent)%")
                    .monospacedDigit()
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: row.name)
                    Spacer(minLength: DS.Spacing.sm)
                    Text(word)
                        .font(DS.Typography.metadata)
                }
                HStack(spacing: DS.Spacing.md) {
                    PaceBar(fraction: fraction, target: StatsPace.targetFraction)
                    Text("\(percent)%")
                        .font(DS.Typography.metadata)
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.secondaryText)
                        .frame(minWidth: 44, alignment: .trailing)
                }
            }
        }
        .foregroundStyle(DS.Colors.primaryText)
        .padding(.vertical, DS.Spacing.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.name), \(word), \(percent) percent of target. \(row.actual) of \(row.expected) expected connections")
    }

    private var unmeasured: some View {
        LabeledContent {
            if row.trackedCount == 0 {
                Text("No one yet")
                    .foregroundStyle(DS.Colors.secondaryText)
            }
        } label: {
            Text(verbatim: row.name)
                .foregroundStyle(DS.Colors.secondaryText)
        }
        .labeledContentStyle(SettingsValueStyle(minHeight: nil))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.trackedCount == 0
            ? "\(row.name), no one at this frequency yet"
            : "\(row.name), not measured in this range")
    }
}

/// An ink fill 6 pt tall on a `tertiarySystemFill` track; an optional 1.5 pt
/// `secondaryText` mark 14 pt tall shows the target (DESIGN.md Stats).
struct PaceBar: View {
    let fraction: Double
    var target: Double?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(DS.Colors.barTrack)
                    .frame(height: 6)
                Rectangle()
                    .fill(DS.Colors.ink)
                    .frame(width: proxy.size.width * min(max(fraction, 0), 1), height: 6)
                if let target {
                    Rectangle()
                        .fill(DS.Colors.secondaryText)
                        .frame(width: 1.5, height: 14)
                        .offset(x: proxy.size.width * target - 0.75)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }
}
