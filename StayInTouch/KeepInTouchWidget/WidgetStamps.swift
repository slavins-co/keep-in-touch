//
//  WidgetStamps.swift
//  KeepInTouchWidget
//
//  Widget stamps (#450) and the one widget row (P31, #470). `StampView` at
//  DESIGN.md's widget size, initials only (the widget never fetches photos).
//  In accented (tinted) and vibrant rendering modes the system flattens every
//  fill to one tint, which left the stamp a blank shape; there the stamp is
//  drawn as its perforated outline with the initials, both in the accent
//  group, so it stays legible. In circle mode (#518) the outline is a circle.
//

import SwiftUI
import WidgetKit

/// DESIGN.md Layout, Widgets.
enum WidgetMetrics {
    /// Type stops growing here; from accessibility sizes the small widget
    /// shows one person with no stamp, the medium two rows.
    static let typeCap = DynamicTypeSize.accessibility1
    /// Rows on the small widget, the medium, and the medium at accessibility sizes.
    static let smallRows = 2
    static let mediumRows = 3
    static let mediumRowsAtAccessibilitySizes = 2
}

/// One stamp in a widget, aware of the rendering mode.
struct WidgetStamp: View {
    let initials: String
    let colorHex: String
    var width: CGFloat = StampSize.widget.base

    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.avatarStyle) private var avatarStyle

    var body: some View {
        if renderingMode == .fullColor {
            StampView(initials: initials, colorHex: colorHex, width: width)
        } else {
            ZStack {
                outline
                Text(initials)
                    .font(.system(size: width * StampView.initialsScale * 0.75, weight: .bold).width(.compressed))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, width * StampView.fieldInset)
            }
            .frame(width: width, height: width * StampView.aspect)
            .widgetAccentable()
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var outline: some View {
        let lineWidth = max(0.75, width * 0.03)
        switch avatarStyle {
        case .stamp:
            PerforatedEdge(stampWidth: width).stroke(.primary, lineWidth: lineWidth)
        case .circle:
            Circle().stroke(.primary, lineWidth: lineWidth).frame(width: width, height: width)
        }
    }
}

/// Stamps for people sharing the same day (#329). Renders up to 3, the
/// primary first, 0.25 x width apart and never overlapping, so each stamp's
/// perforations stay whole (DESIGN.md Stamp spacing).
struct StackedStampsView: View {
    let stamps: [(initials: String, colorHex: String)]
    var width: CGFloat = StampSize.widget.base

    var body: some View {
        HStack(spacing: width * 0.25) {
            ForEach(Array(stamps.prefix(StampSpacing.maxChipStamps).enumerated()), id: \.offset) { _, stamp in
                WidgetStamp(initials: stamp.initials, colorHex: stamp.colorHex, width: width)
            }
        }
    }
}

/// Stamp treatment for a birthday cohort: one stamp when alone, a row of
/// stamps when several share the day.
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
            WidgetStamp(initials: cohort.primary.initials, colorHex: cohort.primary.avatarColorHex, width: width)
        }
    }
}

/// What a widget row shows. Built from an at-risk person or a birthday cohort.
struct WidgetRowContent {
    let name: String
    /// Used when the full name won't fit on one line.
    let shortName: String
    let dueWords: String
    let isPastDue: Bool
    let accessibilityLabel: String
    let stamps: [(initials: String, colorHex: String)]

    init(person: OverduePerson) {
        name = person.displayName
        shortName = person.displayShortName
        dueWords = person.status.subtitle
        if case .overdue = person.status { isPastDue = true } else { isPastDue = false }
        accessibilityLabel = person.widgetAccessibilityLabel
        stamps = [(person.initials, person.avatarColorHex)]
    }

    init(cohort: BirthdayCohort) {
        name = cohort.smallWidgetName
        shortName = cohort.additionalCount > 0
            ? cohort.smallWidgetName
            : cohort.primary.displayShortName
        dueWords = cohort.primary.dueWords
        isPastDue = false
        accessibilityLabel = "\(cohort.smallWidgetName), \(cohort.primary.dueWords)"
        stamps = cohort.stackedAvatars.map { ($0.initials, $0.avatarColorHex) }
    }

    init(birthday: BirthdaySummary) {
        name = birthday.displayName
        shortName = birthday.displayShortName
        dueWords = birthday.dueWords
        isPastDue = false
        accessibilityLabel = "\(birthday.displayName), \(birthday.dueWords)"
        stamps = [(birthday.initials, birthday.avatarColorHex)]
    }
}

/// One widget row (DESIGN.md Layout, Widgets): a 28 pt stamp, 8 pt, the name
/// in New York headline on one line over the due words in SF Pro footnote,
/// brick only on past-due words. One VoiceOver element. Several stamps (a
/// shared birthday) take their own line above the name in compact rows.
struct WidgetRowView: View {
    let content: WidgetRowContent
    /// Small widgets: the due words may wrap to 3 lines.
    var compact = false
    var showsStamp = true

    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        Group {
            if compact && content.stamps.count > 1 && showsStamp {
                VStack(alignment: .leading, spacing: 6) {
                    StackedStampsView(stamps: content.stamps)
                    words
                }
            } else {
                HStack(alignment: .top, spacing: StampSpacing.toTextInChips) {
                    if showsStamp {
                        StackedStampsView(stamps: content.stamps)
                    }
                    words
                    Spacer(minLength: 0)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(content.accessibilityLabel)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 1) {
            ViewThatFits(in: .horizontal) {
                Text(content.name)
                Text(content.shortName)
            }
            .font(.system(.headline, design: .serif, weight: .semibold))
            .foregroundStyle(.primary)
            .lineLimit(1)
            .widgetAccentable()
            Text(content.dueWords)
                .font(.footnote)
                .foregroundStyle(dueColor)
                .lineLimit(compact ? 3 : 1)
                .fixedSize(horizontal: false, vertical: compact)
        }
    }

    /// In accented and vibrant modes the words carry status, not color.
    private var dueColor: Color {
        guard renderingMode == .fullColor else { return .secondary }
        return content.isPastDue ? Palette.pastDue : Palette.secondaryText
    }
}
