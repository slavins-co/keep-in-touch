//
//  MethodBreakdownChart.swift
//  KeepInTouch
//

import Charts
import SwiftUI

struct MethodBreakdownChart: View {
    let rows: [StatsSnapshot.MethodRow]
    let totalEvents: Int

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            sectionHeader

            if rows.isEmpty {
                Text("No connections in this range.")
                    .font(DS.Typography.metadata)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .padding(.vertical, DS.Spacing.md)
            } else {
                HStack(alignment: .center, spacing: DS.Spacing.lg) {
                    donut
                    legend
                }
                .padding(DS.Spacing.md)
                .background(DS.Colors.background)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
            }
        }
    }

    private var sectionHeader: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text("How you showed up")
                .font(DS.Typography.title)
            Text("Breakdown of \(totalEvents) connection\(totalEvents == 1 ? "" : "s") by method.")
                .font(DS.Typography.caption)
                .foregroundStyle(DS.Colors.secondaryText)
        }
    }

    private var donut: some View {
        Chart(rows) { row in
            SectorMark(
                angle: .value("Count", row.count),
                innerRadius: .ratio(0.6),
                angularInset: 1.5
            )
            .cornerRadius(2)
            .foregroundStyle(color(for: row.method))
        }
        .frame(width: 120, height: 120)
        .accessibilityLabel("Method breakdown donut chart")
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            ForEach(rows) { row in
                HStack(spacing: DS.Spacing.sm) {
                    Circle()
                        .fill(color(for: row.method))
                        .frame(width: 10, height: 10)
                        .frame(width: 18)
                        .accessibilityHidden(true)
                    Text(row.method.displayName)
                        .font(DS.Typography.metadata)
                    Spacer()
                    Text("\(Int((row.percent * 100).rounded()))%")
                        .font(DS.Typography.captionBold)
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.secondaryText)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(row.method.displayName): \(row.count) connection\(row.count == 1 ? "" : "s"), \(Int((row.percent * 100).rounded())) percent")
            }
        }
    }

    /// Stable per-method shade of ink (#446: no status colors as chart
    /// categories). The legend's swatch, name and percentage carry the
    /// category; the shade only links a slice to its row.
    private func color(for method: TouchMethod) -> Color {
        switch method {
        case .text:     return DS.Colors.ink
        case .call:     return DS.Colors.ink.opacity(0.78)
        case .irl:      return DS.Colors.ink.opacity(0.6)
        case .email:    return DS.Colors.ink.opacity(0.44)
        case .facetime: return DS.Colors.ink.opacity(0.3)
        case .other:    return DS.Colors.ink.opacity(0.18)
        }
    }
}
