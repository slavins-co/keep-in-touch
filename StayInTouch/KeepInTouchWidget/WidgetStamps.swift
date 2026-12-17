//
//  WidgetStamps.swift
//  KeepInTouchWidget
//
//  Widget stamps (#450): `StampView` at DESIGN.md's widget size, initials
//  only (the widget never fetches photos). Replaces the round avatars.
//

import SwiftUI

/// Stamps for people sharing the same day (#329). Renders up to 3, the
/// primary first, 0.25 x width apart and never overlapping, so each stamp's
/// perforations stay whole (DESIGN.md Stamp spacing).
struct StackedStampsView: View {
    let stamps: [(initials: String, colorHex: String)]
    var width: CGFloat = StampSize.widget.base

    var body: some View {
        HStack(spacing: width * 0.25) {
            ForEach(Array(stamps.prefix(StampSpacing.maxChipStamps).enumerated()), id: \.offset) { _, stamp in
                StampView(initials: stamp.initials, colorHex: stamp.colorHex, width: width)
            }
        }
    }
}

/// Stamp treatment for a birthday cohort on single-slot surfaces: one stamp
/// when alone, a row of stamps when several share the day.
struct BirthdayCohortStamps: View {
    let cohort: BirthdayCohort
    var width: CGFloat = StampSize.widget.base

    var body: some View {
        if cohort.additionalCount > 0 {
            StackedStampsView(
                stamps: cohort.stackedAvatars.map { ($0.initials, $0.avatarColorHex) },
                width: width
            )
        } else {
            StampView(
                initials: cohort.primary.initials,
                colorHex: cohort.primary.avatarColorHex,
                width: width
            )
        }
    }
}
