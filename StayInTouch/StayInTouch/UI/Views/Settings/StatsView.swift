//
//  StatsView.swift
//  KeepInTouch
//
//  One grouped list, no cards (P29): the range, pace by frequency, then how
//  you showed up.
//

import SwiftUI

struct StatsView: View {
    @StateObject private var viewModel: StatsViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(viewModel: StatsViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        List {
            rangeSection
            content
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Stats & insights")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { viewModel.load() }
        .onChange(of: viewModel.range) { _, _ in
            MotionPolicy.withMotion(Motion.sheet, reduceMotion: reduceMotion) {
                viewModel.load()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .personDidChange)) { _ in
            viewModel.load()
        }
    }

    private var rangeSection: some View {
        Section {
            Picker("Time range", selection: $viewModel.range) {
                ForEach(StatsRange.allCases) { range in
                    Text(range.displayName).tag(range)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        } footer: {
            Text(viewModel.range.subtitle)
                .foregroundStyle(DS.Colors.secondaryText)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.snapshot?.state {
        case .none, .some(.empty):
            emptyState(
                title: "No data yet",
                message: "Log a few connections, and your pace shows here.",
                systemImage: Symbols.stats
            )
        case .some(.emptyForRange):
            emptyState(
                title: "No connections in this range",
                message: viewModel.range == .days30 ? "Try 90 days." : nil,
                systemImage: "calendar"
            )
        case .some(.ready(let cadenceRows, let methodRows, let total)):
            CadencePerformanceChart(rows: cadenceRows, range: viewModel.range)
            MethodBreakdownChart(rows: methodRows, totalEvents: total, range: viewModel.range)
        }
    }

    private func emptyState(title: String, message: String?, systemImage: String) -> some View {
        Section {
            ContentUnavailableView {
                Label(title, systemImage: systemImage)
            } description: {
                if let message {
                    Text(message)
                        .foregroundStyle(DS.Colors.secondaryText)
                }
            }
            .listRowBackground(Color.clear)
        }
    }
}
