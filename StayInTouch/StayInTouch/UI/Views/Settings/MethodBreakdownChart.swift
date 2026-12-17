//
//  MethodBreakdownChart.swift
//  KeepInTouch
//
//  "How you showed up" (P29): a ranked list of method words with ink bars,
//  in place of the six-shade donut. Bars are relative to the top method;
//  the percentage trails in tabular digits.
//

import SwiftUI

struct MethodBreakdownChart: View {
    let rows: [StatsSnapshot.MethodRow]
    let totalEvents: Int
    let range: StatsRange

    private var ranked: [StatsSnapshot.MethodRow] {
        rows.sorted { $0.count != $1.count ? $0.count > $1.count : $0.method.displayName < $1.method.displayName }
    }

    var body: some View {
        Section {
            if rows.isEmpty {
                Text("No connections in this range.")
                    .foregroundStyle(DS.Colors.secondaryText)
            } else {
                let top = Double(ranked.first?.count ?? 1)
                ForEach(ranked) { row in
                    MethodRow(row: row, fraction: top > 0 ? Double(row.count) / top : 0)
                }
            }
        } header: {
            Text("How you showed up")
        } footer: {
            if totalEvents > 0 {
                Text(StatsPace.methodFooter(total: totalEvents, range: range))
                    .foregroundStyle(DS.Colors.secondaryText)
            }
        }
    }
}

private struct MethodRow: View {
    let row: StatsSnapshot.MethodRow
    let fraction: Double

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var labelWidth: CGFloat = 92

    private var percent: Int { Int((row.percent * 100).rounded()) }

    var body: some View {
        SwiftUI.Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    Text(row.method.displayName)
                    PaceBar(fraction: fraction)
                    percentText
                }
            } else {
                HStack(spacing: DS.Spacing.md) {
                    Text(row.method.displayName)
                        .frame(width: labelWidth, alignment: .leading)
                    PaceBar(fraction: fraction)
                    percentText
                        .frame(minWidth: 44, alignment: .trailing)
                }
            }
        }
        .foregroundStyle(DS.Colors.primaryText)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String.inflected("\(row.method.displayName), ^[\(row.count) connection](inflect: true), \(percent) percent"))
    }

    private var percentText: some View {
        Text("\(percent)%")
            .font(DS.Typography.metadata)
            .monospacedDigit()
            .foregroundStyle(DS.Colors.secondaryText)
    }
}
