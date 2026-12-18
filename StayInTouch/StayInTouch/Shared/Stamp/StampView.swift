//
//  StampView.swift
//  KeepInTouch
//
//  A person as a postage stamp (#450, P4; DESIGN.md Components, Stamp sizes
//  and Stamp spacing). Replaces the round avatars in the app and the widget.
//  Decorative: hidden from VoiceOver, the name next to it carries the person
//  (I57). The app hands in the contact photo it fetched by `cnIdentifier`
//  (I34, `ContactStampView`); the widget draws initials only.
//  Circle mode (#518): with `\.avatarStyle` = `.circle` the same field is
//  clipped to a circle of diameter `width`, centered in the same
//  `width x width * aspect` frame, with no perforations, paper or edge.
//

import SwiftUI

struct StampView: View {
    let initials: String
    let colorHex: String
    let width: CGFloat
    var photo: Image? = nil

    @Environment(\.avatarStyle) private var avatarStyle

    /// Height is 1.2 x width everywhere.
    static let aspect: CGFloat = 1.2
    /// The field sits 0.12 x width in from every side.
    static let fieldInset: CGFloat = 0.12
    /// SF Pro Compressed bold at 0.6 x width (DESIGN.md Stamp spacing).
    static let initialsScale: CGFloat = 0.6
    /// Initials stay inside the field less this much a side, then shrink.
    static let initialsSideMargin: CGFloat = 0.06
    /// Decorative: the name beside the stamp carries the person (I57).
    static let isHiddenFromAccessibility = true

    var body: some View {
        SwiftUI.Group {
            switch avatarStyle {
            case .stamp: stamp
            case .circle: circle
            }
        }
        .frame(width: width, height: width * Self.aspect)
        .compositingGroup()
        .shadow(color: .black.opacity(0.08), radius: 1, y: 0.5)
        .accessibilityHidden(Self.isHiddenFromAccessibility)
    }

    private var stamp: some View {
        let edge = PerforatedEdge(stampWidth: width)
        let inset = width * Self.fieldInset

        return ZStack {
            edge.fill(Palette.stampPaper)
            edge.stroke(Palette.stampEdge, lineWidth: max(0.75, width * 0.022))
            StampFieldView(initials: initials, colorHex: colorHex, stampWidth: width, fieldWidth: width - inset * 2, photo: photo)
                .frame(width: width - inset * 2, height: width * Self.aspect - inset * 2)
                .clipShape(.rect(cornerRadius: width * 0.04))
        }
    }

    /// The same field in a circle of diameter `width`; the frame keeps the
    /// stamp's height so layouts don't move.
    private var circle: some View {
        StampFieldView(initials: initials, colorHex: colorHex, stampWidth: width, fieldWidth: width, photo: photo)
            .frame(width: width, height: width)
            .clipShape(.circle)
    }
}

/// The stamp's field: the contact photo, aspect-filled, or the muted field
/// color with initials. The caller frames and clips it to the field, so a
/// photo of any aspect never covers the paper or the perforations.
private struct StampFieldView: View {
    let initials: String
    let colorHex: String
    let stampWidth: CGFloat
    /// The width the initials fit inside: the field's in stamp mode, the circle's diameter in circle mode.
    let fieldWidth: CGFloat
    let photo: Image?

    var body: some View {
        let field = StampFields.field(for: colorHex)
        if let photo {
            Color.clear.overlay {
                photo
                    .resizable()
                    .scaledToFill()
            }
        } else {
            field.background.color
                .overlay {
                    Text(initials)
                        .font(.system(size: stampWidth * StampView.initialsScale, weight: .bold).width(.compressed))
                        .foregroundStyle(field.initials.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(width: fieldWidth - stampWidth * StampView.initialsSideMargin * 2)
                }
        }
    }
}

/// DESIGN.md's stamp sizes. A scaled context reads its width through
/// `@ScaledMetric` from `base` and clamps at `cap`; a fixed one stays at
/// `base`.
struct StampSize: Equatable, Sendable {
    let base: CGFloat
    let cap: CGFloat

    /// Home and Contacts rows, Paused and Snoozed rows, the log sheet
    /// header: 36, scaled relative to `.body`, capped at 52.
    static let row = StampSize(base: 36, cap: 52)
    /// Person detail, cancelled: 64, scaled relative to `.title`, cap 96.
    static let detail = StampSize(base: 64, cap: 96)
    /// Onboarding hero, cancelled: 72, fixed.
    static let onboardingHero = StampSize(fixed: 72)
    /// Onboarding later steps: 44, fixed.
    static let onboardingStep = StampSize(fixed: 44)
    /// Onboarding register sample: 30, fixed.
    static let onboardingSample = StampSize(fixed: 30)
    /// Onboarding contact picker rows: 24, fixed.
    static let picker = StampSize(fixed: 24)
    /// Widgets: 28, fixed.
    static let widget = StampSize(fixed: 28)
    /// Recent-group chips: 24, fixed.
    static let chip = StampSize(fixed: 24)
    /// Bulk log sheet chips: 36, fixed (Brad's sign-off on PR-8, 2026-12-16:
    /// at 24 the remove badge covered most of the stamp).
    static let bulkChip = StampSize(fixed: 36)

    init(base: CGFloat, cap: CGFloat) {
        self.base = base
        self.cap = cap
    }

    init(fixed: CGFloat) {
        self.init(base: fixed, cap: fixed)
    }

    /// The width to draw: the scaled metric, never above the cap.
    func width(scaled: CGFloat) -> CGFloat {
        min(scaled, cap)
    }
}

/// DESIGN.md Stamp spacing, in points.
enum StampSpacing {
    /// Stamp to its text in rows: register, Paused and Snoozed, the log
    /// sheet header, the onboarding picker and register sample.
    static let toTextInRows: CGFloat = 14
    /// Stamp to its text in chips and widgets.
    static let toTextInChips: CGFloat = 8
    /// At accessibility sizes the stamp sits this far above the name block.
    static let aboveNameAtAccessibilitySizes: CGFloat = 8
    /// Select check to stamp.
    static let checkToStamp: CGFloat = 14
    /// Adjacent stamps in a recent-group chip: 0.25 x 24, never overlapping.
    static let betweenChipStamps: CGFloat = 6
    /// Recent-group chip: leading end to the first stamp.
    static let recentChipLeading: CGFloat = 14
    /// Recent-group chip: last stamp to the names.
    static let recentChipStampsToNames: CGFloat = 8
    /// Recent-group chip: trailing end.
    static let recentChipTrailing: CGFloat = 14
    /// Most stamps in a recent-group chip.
    static let maxChipStamps = 3
}
