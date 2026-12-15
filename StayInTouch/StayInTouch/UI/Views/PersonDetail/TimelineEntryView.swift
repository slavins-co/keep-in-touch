//
//  TimelineEntryView.swift
//  KeepInTouch
//

import SwiftUI

struct TimelineEntryView: View {
    let event: TouchEvent
    let isLatest: Bool
    let isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: DS.Spacing.md) {
            // Timeline column — line extends through content bottom padding
            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .fill(DS.Colors.timelineCircleFill)
                    Circle()
                        .strokeBorder(
                            isLatest ? DS.Colors.timelineCircleLatest : DS.Colors.timelineCircleOther,
                            lineWidth: isLatest ? 3 : 2
                        )
                }
                .frame(width: 16, height: 16)

                if !isLast {
                    Rectangle()
                        .fill(DS.Colors.timelineLine)
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: 16)

            // Content column — bottom padding here so timeline line bridges the gap
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                // Side by side when it fits; stacked at large text sizes so
                // nothing truncates.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) {
                        titleText
                        Spacer()
                        dateText
                    }
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        titleText
                        dateText
                    }
                }
                if let notes = event.notes, !notes.isEmpty {
                    Text(notes)
                        .font(DS.Typography.timelineNotes)
                        .foregroundStyle(DS.Colors.secondaryText)
                }
            }
            .padding(.bottom, isLast ? 0 : DS.Spacing.lg)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
        .accessibilityHint("Opens editor with additional options")
    }

    private var titleText: some View {
        Text("\(event.method.displayName)\(event.timeOfDay.map { " \u{00B7} \($0.rawValue)" } ?? "")")
            .font(.body.weight(.semibold))
    }

    private var dateText: some View {
        Text(event.at.formatted(date: .abbreviated, time: .omitted))
            .font(.body)
            .foregroundStyle(DS.Colors.secondaryText)
    }

    private var accessibilityDescription: String {
        let method = event.method.displayName
        let date = event.at.formatted(date: .abbreviated, time: .omitted)
        let timeOfDay = event.timeOfDay.map { ", \($0.rawValue)" } ?? ""
        let notes = event.notes.map { ", \($0)" } ?? ""
        return "\(method)\(timeOfDay) on \(date)\(notes)"
    }
}
