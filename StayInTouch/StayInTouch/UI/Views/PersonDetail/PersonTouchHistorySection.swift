//
//  PersonTouchHistorySection.swift
//  KeepInTouch
//
//  The ledger, "Correspondence" (P19, #462; DESIGN.md Layout, Ledger): one
//  line per touch with hairlines between, a year heading where the year
//  changes. A tap opens Edit; the context menu keeps Edit and Delete (I3).
//  "See all" still opens the full list past three.
//

import SwiftUI

struct PersonTouchHistorySection: View {
    @ObservedObject var viewModel: PersonDetailViewModel
    @Binding var showFullHistory: Bool
    var onEditTouch: (TouchEvent) -> Void
    var onDeleteTouch: (TouchEvent) -> Void

    /// Shown before "See all".
    static let collapsedCount = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading
            if viewModel.touchEvents.isEmpty {
                Text("No connections yet")
                    .font(DS.Typography.body)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .padding(.vertical, DS.Spacing.md)
            } else {
                ForEach(LedgerRow.rows(for: visibleEvents, now: Date())) { row in
                    if let year = row.yearHeading {
                        yearHeading(year)
                    }
                    line(row.event)
                }
            }
        }
    }

    private var visibleEvents: [TouchEvent] {
        showFullHistory ? viewModel.touchEvents : Array(viewModel.touchEvents.prefix(Self.collapsedCount))
    }

    private var heading: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Correspondence")
                .font(DS.Typography.sectionLabel)
                .foregroundStyle(DS.Colors.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: DS.Spacing.sm)
            if viewModel.touchEvents.count > Self.collapsedCount {
                Button(showFullHistory ? "Hide" : "See all") {
                    showFullHistory.toggle()
                }
                .font(DS.Typography.sectionLabel)
                .foregroundStyle(DS.Colors.ink)
                .frame(minHeight: DS.Spacing.tapTarget)
                .contentShape(.rect)
                .buttonStyle(.plain)
                .accessibilityLabel(showFullHistory ? "Hide full history" : "See all \(viewModel.touchEvents.count) connections")
            }
        }
        .frame(minHeight: DS.Spacing.tapTarget, alignment: .leading)
    }

    /// "2025", New York headline semibold, 20 pt above and 2 pt below.
    private func yearHeading(_ year: Int) -> some View {
        Text(String(year))
            .font(DS.Typography.ledgerYear)
            .foregroundStyle(DS.Colors.primaryText)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, DS.Spacing.xl)
            .padding(.bottom, DS.Spacing.xxs)
    }

    private func line(_ event: TouchEvent) -> some View {
        Button {
            onEditTouch(event)
        } label: {
            LedgerLineView(event: event)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the editor")
        .contextMenu {
            Button {
                onEditTouch(event)
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            Button(role: .destructive) {
                onDeleteTouch(event)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}
