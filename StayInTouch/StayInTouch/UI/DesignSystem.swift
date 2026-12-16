//
//  DesignSystem.swift
//  KeepInTouch
//
//  Design system foundation for the UX redesign (Issue #24).
//  All views reference DS tokens instead of hardcoding values.
//

import SwiftUI

// MARK: - Design System Namespace

enum DS {

    // MARK: - Colors

    enum Colors {
        // MARK: DESIGN.md tokens (#446)
        // Values live in `Shared/Palette.swift` so the widget reads the same
        // ones. Views never branch on `colorScheme`; these adapt by trait.

        /// The one accent: everything tappable. `AccentColor` mirrors it.
        static let ink = Palette.ink
        /// Brick. Past-due lines only, due today included (Q5).
        static let pastDue = Palette.pastDue
        /// The page (DESIGN.md `paper`). An asset, not a hex pair, because
        /// the launch screen (`UILaunchScreen` > `UIColorName`) reads it too;
        /// `PaletteTests` pins it to `Palette.paper`.
        static let paper = Color(.paper)
        /// Labels on an ink fill (the Log button, Get started).
        static let onInk = Palette.onInk
        static let stampPaper = Palette.stampPaper
        static let stampEdge = Palette.stampEdge

        // Backgrounds
        static let background = Color(.systemBackground)
        static let secondaryBackground = Color(.secondarySystemBackground)
        static let groupedBackground = Color(.systemGroupedBackground)

        // Text
        static let primaryText = Color(.label)
        /// DESIGN.md `secondaryText`: 5.9:1 on paper in light mode where
        /// system `.secondary` is 3.4:1; steps up under Increased Contrast.
        static let secondaryText = Palette.secondaryText
        static let tertiaryText = Color(.tertiaryLabel)

        // Accent & Actions
        static let accent = ink
        static let destructive = Color.red
        static let muted = Color(.systemGray4)
        /// Opacity for controls when `!isEnabled` (#404).
        static let disabledOpacity: Double = 0.4

        // Dividers
        static let separator = Color(.separator)

        // MARK: Adaptive Surfaces (light/dark)

        static let pageBg = adaptive(light: "FFFFFF", dark: "111111")
        static let surfaceElevated = adaptive(light: "F2F2F7", dark: "1C1C1E")
        static let surfaceSecondary = adaptive(light: "E5E5EA", dark: "2C2C2E")
        static let surfaceTertiary = adaptive(light: "D1D1D6", dark: "3C3C3E")

        // MARK: Adaptive Borders

        static let borderSubtle = adaptiveColor(
            light: UIColor.separator,
            dark: UIColor.white.withAlphaComponent(0.05)
        )
        static let borderMedium = adaptiveColor(
            light: UIColor.separator,
            dark: UIColor.white.withAlphaComponent(0.10)
        )

        // MARK: Adaptive Text

        static let textFaint = adaptiveColor(light: UIColor(Color(hex: "4B5563")), dark: UIColor(Color(hex: "6B7280")))
        static let textMuted = adaptiveColor(light: UIColor(Color(hex: "6B7280")), dark: UIColor(Color(hex: "9CA3AF")))

        // MARK: Action Buttons

        static let actionButtonBackground = adaptive(light: "2D3339", dark: "2C2C2E")
        static let actionButtonPressed = adaptive(light: "1F252B", dark: "3C3C3E")
        static let actionButtonIconBg = Color.white.opacity(0.1)
        // DESIGN: Light/dark structural difference — action button icon circles: white/10% circle in light / absent in dark (direct white icons)
        static let actionButtonIconCircleOpacity = adaptiveColor(
            light: UIColor.white.withAlphaComponent(0.1),
            dark: UIColor.clear
        )
        static let actionButtonBorder = adaptiveColor(
            light: UIColor.clear,
            dark: UIColor.white.withAlphaComponent(0.05)
        )
        static let actionButtonShadow = adaptiveColor(
            light: UIColor.black.withAlphaComponent(0.1),
            dark: UIColor.clear
        )

        // MARK: Notes Card

        static let notesText = adaptiveColor(
            light: UIColor.label,
            dark: UIColor(Color(hex: "D1D5DB"))
        )
        static let notesPlaceholder = adaptiveColor(
            light: UIColor.placeholderText,
            dark: UIColor(Color(hex: "6B7280"))
        )

        // MARK: Timeline

        static let timelineLine = adaptiveColor(
            light: UIColor.systemGray5,
            dark: UIColor.white.withAlphaComponent(0.10)
        )
        static let timelineCircleFill = adaptiveColor(
            light: UIColor.white,
            dark: UIColor(Color(hex: "1C1C1E"))
        )
        static let timelineCircleOther = adaptiveColor(
            light: UIColor.systemGray3,
            dark: UIColor(Color(hex: "4B5563"))
        )

        // MARK: Contact Settings

        static let settingsGearIcon = adaptiveColor(
            light: UIColor.secondaryLabel,
            dark: UIColor(Color(hex: "6B7280"))
        )
        static let settingsTitle = adaptiveColor(
            light: UIColor.label,
            dark: UIColor.white
        )
        static let settingsChevron = adaptiveColor(
            light: UIColor.secondaryLabel,
            dark: UIColor(Color(hex: "6B7280"))
        )
        /// Row labels and section labels in Contact Settings (#446: was
        /// system secondary, 3.4:1 in light).
        static let settingsItemLabel = secondaryText
        static let settingsItemValue = adaptiveColor(
            light: UIColor.label,
            dark: UIColor(Color(hex: "D1D5DB"))
        )
        static let settingsSeparator = adaptiveColor(
            light: UIColor.separator,
            dark: UIColor.white.withAlphaComponent(0.05)
        )
        static let settingsRemoveText = adaptiveColor(
            light: UIColor.systemRed,
            dark: UIColor(Color(hex: "F87171"))
        )
        static let settingsCardBg = adaptiveColor(
            light: UIColor.systemGray6,
            dark: UIColor(Color(hex: "1C1C1E"))
        )
        static let settingsIconCircle = adaptiveColor(
            light: UIColor.systemGray5,
            dark: UIColor.white.withAlphaComponent(0.10)
        )
        static let settingsSnoozePillBorder = adaptiveColor(
            light: UIColor.systemGray4,
            dark: UIColor.white.withAlphaComponent(0.15)
        )
        // MARK: Group Badge

        static let groupBadgeBackground = adaptiveColor(
            light: UIColor.systemGray5,
            dark: UIColor(Color(hex: "2C2C2E"))
        )
        static let groupBadgeText = secondaryText

        // MARK: Section Header

        static let sectionHeaderBg = adaptiveColor(
            light: UIColor.systemBackground.withAlphaComponent(0.95),
            dark: UIColor(Color(hex: "111111")).withAlphaComponent(0.95)
        )

        // MARK: Search Bar

        static let searchBarBackground = adaptiveColor(
            light: UIColor.white,
            dark: UIColor(Color(hex: "1C1C1E"))
        )
        static let searchBarIcon = adaptiveColor(
            light: UIColor.tertiaryLabel,
            dark: UIColor(Color(hex: "9CA3AF"))
        )
        static let searchBarBorder = adaptiveColor(
            light: UIColor.systemGray5,
            dark: UIColor.white.withAlphaComponent(0.10)
        )
        static let searchBarShadow = adaptiveColor(
            light: UIColor.black.withAlphaComponent(0.1),
            dark: UIColor.clear
        )

        // MARK: Detail Hero

        // DESIGN: Light/dark structural difference — hero avatar ring: solid white 4px light / white/5% dark
        static let heroAvatarRing = adaptiveColor(
            light: UIColor.white,
            dark: UIColor.white.withAlphaComponent(0.05)
        )
        static let ctaContainerBg = adaptiveColor(
            light: UIColor.systemBackground,
            dark: UIColor(Color(hex: "1C1C1E"))
        )
        // MARK: Sheet Overlay

        // DESIGN: Light/dark structural difference — sheet overlay: black/40% light / black/60% dark
        static let sheetOverlay = adaptiveColor(
            light: UIColor.black.withAlphaComponent(0.4),
            dark: UIColor.black.withAlphaComponent(0.6)
        )

        // MARK: Sheet Chrome

        static let sheetDragHandle = adaptiveColor(
            light: UIColor.systemGray3,
            dark: UIColor.white.withAlphaComponent(0.2)
        )
        static let sheetCloseButtonFg = adaptiveColor(
            light: UIColor.secondaryLabel,
            dark: UIColor(Color(hex: "9CA3AF"))
        )
        static let sheetCloseButtonBg = adaptiveColor(
            light: UIColor.systemGray5,
            dark: UIColor(Color(hex: "2C2C2E"))
        )

        // MARK: Row Separator

        static let rowSeparator = adaptiveColor(
            light: UIColor.systemGray6,
            dark: UIColor.white.withAlphaComponent(0.05)
        )

        // MARK: Adaptive Helpers

        /// Creates a Color from hex strings that adapts to light and dark mode
        /// and, when given the contrast values, to Increased Contrast
        /// (`Palette.HexPair` reads `accessibilityContrast`).
        private static func adaptive(
            light: String,
            dark: String,
            increasedContrastLight: String? = nil,
            increasedContrastDark: String? = nil
        ) -> Color {
            Palette.HexPair(
                light: light,
                dark: dark,
                increasedContrastLight: increasedContrastLight,
                increasedContrastDark: increasedContrastDark
            ).color
        }

        /// Creates a Color that adapts between light and dark mode using UIColors directly.
        private static func adaptiveColor(light: UIColor, dark: UIColor) -> Color {
            Color(UIColor { trait in
                trait.userInterfaceStyle == .dark ? dark : light
            })
        }

        // MARK: Theme-Aware Avatar Colors

        /// Returns muted background and text colors for avatars based on color scheme.
        /// Light mode: stored hex as background, a dark same-hue ink that
        /// passes WCAG AA (`AvatarColors.lightModeTextHex`, #405).
        /// Dark mode: muted variants per dark mode addendum spec, sourced
        /// from `AvatarColors.entries` so a new palette color resolves in
        /// both modes without a parallel edit here. Unknown hexes fall
        /// back to `AvatarColors.fallbackEntry`.
        static func avatarColors(for hex: String, scheme: ColorScheme) -> (background: Color, text: Color) {
            // Empty or malformed hexes resolve to the palette fallback so the
            // initials always use a contrast-tested pair (#405 review).
            let resolved = AvatarColors.resolvedHex(hex)
            guard scheme == .dark else {
                return (Color(hex: resolved), Color(hex: AvatarColors.lightModeTextHex(forBackground: resolved)))
            }
            let entry = AvatarColors.entry(forLightHex: resolved) ?? AvatarColors.fallbackEntry
            return (Color(hex: entry.darkBackgroundHex), Color(hex: entry.darkTextHex))
        }
    }

    // MARK: - Typography

    enum Typography {

        // MARK: Roles (DESIGN.md Type, #447)
        // New York for headlines, names and numbers; SF Pro for the rest.
        // Every role is a text style, so Dynamic Type and Bold Text work
        // with no extra code. Number columns take `monospacedDigit()`.

        /// New York at a text style. `Font.system(_:design:weight:)`.
        static func serif(_ style: Font.TextStyle, _ weight: Font.Weight = .regular) -> Font {
            .system(style, design: .serif, weight: weight)
        }

        /// Home headline: New York largeTitle bold.
        static let homeHeadline = serif(.largeTitle, .bold)
        /// The person's name on detail: New York largeTitle bold.
        static let personName = serif(.largeTitle, .bold)
        /// Onboarding step titles: New York largeTitle bold.
        static let onboardingTitle = serif(.largeTitle, .bold)
        /// Detail status headline: New York title2 semibold.
        static let statusHeadline = serif(.title2, .semibold)
        /// Register row name: New York title3 semibold.
        static let rowName = serif(.title3, .semibold)
        /// Days column number: New York title2, tabular.
        static let daysNumber = serif(.title2).monospacedDigit()
        /// Ledger date: New York body, tabular.
        static let ledgerDate = serif(.body).monospacedDigit()
        /// Ledger year heading: New York headline semibold, tabular.
        static let ledgerYear = serif(.headline, .semibold).monospacedDigit()
        /// The P.S. mark: New York headline bold (in ink).
        static let psMark = serif(.headline, .bold)
        /// The note for next time: New York body italic.
        static let psNote = serif(.body).italic()
        /// App name on onboarding: New York headline semibold (in ink).
        static let appName = serif(.headline, .semibold)

        /// Home subline, detail body, onboarding description: SF Pro body.
        static let body = Font.body
        /// Nickname and status lines, ledger notes: SF Pro subheadline.
        static let meta = Font.subheadline
        /// Section labels and quick action labels: subheadline semibold,
        /// sentence case, never tracked caps.
        static let sectionLabel = Font.subheadline.weight(.semibold)
        /// Ledger method: SF Pro body semibold.
        static let ledgerMethod = Font.body.weight(.semibold)
        /// The "days" label under the days number: SF Pro caption.
        static let daysLabel = Font.caption
        /// Button labels: SF Pro headline.
        static let button = Font.headline

        // MARK: Legacy tokens
        // Still used by screens the redesign hasn't reached; each later PR
        // moves its call sites to the roles above.

        static let largeTitle = Font.largeTitle.weight(.bold)
        static let heroTitle = Font.title.weight(.bold)
        static let title = Font.title2.weight(.semibold)
        static let contactName = Font.body.weight(.medium)
        static let metadata = Font.subheadline
        static let caption = Font.caption
        static let captionBold = Font.caption.weight(.medium)
        static let sheetHeroName = Font.title2.weight(.bold)
        static let timelineNotes = Font.subheadline
        static let contactCardMeta = Font.footnote.weight(.medium)
        static let ctaButton = Font.callout.weight(.bold)
        static let notesBody = Font.body
        static let settingsHeaderTitle = Font.body.weight(.semibold)
        static let settingsRowLabel = Font.body
        static let settingsSectionLabel = sectionLabel

        // Decorative icon — fixed size, not text content (Apple HIG: decorative elements exempt from Dynamic Type)
        static let onboardingIcon = Font.system(size: 56)
    }

    // MARK: - Spacing

    enum Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let cardPadding: CGFloat = 14
        static let lg: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 24
        static let xxxl: CGFloat = 32
        static let tapTarget: CGFloat = 44  // Apple HIG minimum tap target
        /// Settings menu row height — slightly taller than `tapTarget` so the
        /// row has visual breathing room around its content. **48px is
        /// intentional and not the same as `tapTarget` (44)** — see PR #312
        /// Q12 trade-off. Used across PersonSettingsSection rows.
        static let menuRowHeight: CGFloat = 48

        // MARK: Adaptive Layout Values
        // Font sizes and CGFloat values cannot use UIColor trait-based adaptation,
        // so these functions accept `scheme:` as a pragmatic alternative.

        // DESIGN: Light/dark structural difference — contact row padding: 14px light / 16px dark
        static func contactCardVerticalPadding(scheme: ColorScheme) -> CGFloat {
            scheme == .dark ? lg : cardPadding
        }

        // DESIGN: Light/dark structural difference — avatar-to-text spacing: 14px light / 16px dark
        static func contactCardAvatarSpacing(scheme: ColorScheme) -> CGFloat {
            scheme == .dark ? lg : cardPadding
        }
    }

    // MARK: - Corner Radius

    enum Radius {
        static let sm: CGFloat = 6
        static let md: CGFloat = 10
        static let lg: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 32
        static let full: CGFloat = 999
    }

    // MARK: - Shadows

    enum Shadow {
        static let cardColor = Color.black.opacity(0.05)
        static let cardRadius: CGFloat = 2
        static let cardY: CGFloat = 1
    }

    // MARK: - Motion

    /// Animation durations for SwiftUI transitions. Values are seconds.
    /// **Byte-identical** to the literals they replace — see callsite audit
    /// in PR #312. Names describe usage, not aesthetic intent: `standard`
    /// is the most common (settings expand, filter pills, etc.); `expressive`
    /// is reserved for transient banners; `emphasized` is the long pull-to-
    /// reveal action.
    enum Motion {
        /// Most common — 0.25s. Settings expand/collapse, filter pills.
        static let standard: TimeInterval = 0.25
        /// Slightly longer — 0.3s. Undo/quick-action banners and any
        /// transition where the user benefits from a moment to react.
        static let expressive: TimeInterval = 0.3
        /// Longest — 0.35s. PersonDetailView's pull-to-reveal action.
        static let emphasized: TimeInterval = 0.35
    }

    // MARK: - Timing

    /// Timeouts for transient UI affordances (undo windows, auto-dismiss
    /// banners). Values are seconds. **Byte-identical** to the literals they
    /// replace — do not change without a UX review.
    enum Timing {
        /// Grace period for undoable destructive actions (remove contact,
        /// pending quick action, post-import success banner). 5 s.
        static let undoBannerSeconds: TimeInterval = 5.0

        /// Auto-dismiss for the error toast. Intentionally shorter than
        /// `undoBannerSeconds` — error toasts don't need user action, just
        /// surface failure briefly. 4 s.
        static let errorToastSeconds: TimeInterval = 4.0
    }

    // MARK: - Touch Method Icons

    // Deprecated: `.fill` glyphs (#403). Use `Symbols` outline names; kept until the redesign units migrate.
    static func touchMethodIcon(_ method: TouchMethod) -> String {
        switch method {
        case .text: return "message.fill"
        case .call: return "phone.fill"
        case .irl: return "person.2.fill"
        case .email: return "envelope.fill"
        case .facetime: return "video.fill"
        case .other: return "ellipsis.circle.fill"
        }
    }
}

// MARK: - Reusable Components

struct SubtleDivider: View {
    var body: some View {
        Rectangle()
            .fill(DS.Colors.separator)
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }
}

/// A label whose glyph is informational, not tappable: the glyph in
/// `secondaryText`, the title in the text color (#446). Replaces labels that
/// tinted both glyph and title green, orange or red.
struct InfoLabel: View {
    let title: Text
    let systemImage: String

    init(_ title: LocalizedStringKey, systemImage: String) {
        self.title = Text(title)
        self.systemImage = systemImage
    }

    /// For user data such as a contact's name: shown as is, never looked up
    /// as a localization key.
    init(verbatim title: String, systemImage: String) {
        self.title = Text(verbatim: title)
        self.systemImage = systemImage
    }

    var body: some View {
        Label {
            title
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(DS.Colors.secondaryText)
        }
    }
}

struct GroupPill: View {
    let name: String
    let colorHex: String

    init(group: Group) {
        self.name = group.name
        self.colorHex = group.colorHex
    }

    init(name: String, colorHex: String) {
        self.name = name
        self.colorHex = colorHex
    }

    var body: some View {
        Text(name)
            .font(DS.Typography.caption)
            .foregroundStyle(Color(hex: colorHex))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color(hex: colorHex).opacity(0.12))
            .clipShape(Capsule())
            .accessibilityLabel("Group: \(name)")
    }
}

// MARK: - FlowLayout

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = computeRows(proposal: proposal, subviews: subviews)
        var height: CGFloat = 0
        for (index, row) in rows.enumerated() {
            let rowHeight = row.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
            height += rowHeight
            if index < rows.count - 1 { height += spacing }
        }
        return CGSize(width: proposal.width ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = computeRows(proposal: proposal, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            let rowHeight = row.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
            var x = bounds.minX
            for subview in row {
                let size = subview.sizeThatFits(.unspecified)
                subview.place(at: CGPoint(x: x, y: y + (rowHeight - size.height) / 2), proposal: .unspecified)
                x += size.width + spacing
            }
            y += rowHeight + spacing
        }
    }

    private func computeRows(proposal: ProposedViewSize, subviews: Subviews) -> [[LayoutSubview]] {
        let maxWidth = proposal.width ?? .infinity
        var rows: [[LayoutSubview]] = [[]]
        var currentWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentWidth + size.width > maxWidth && !rows[rows.count - 1].isEmpty {
                rows.append([])
                currentWidth = 0
            }
            rows[rows.count - 1].append(subview)
            currentWidth += size.width + spacing
        }
        return rows
    }
}

// MARK: - View Modifiers

struct FlatSectionModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.vertical, DS.Spacing.md)
    }
}

extension View {
    func flatSection() -> some View {
        modifier(FlatSectionModifier())
    }
}

/// Labels a `.borderedProminent` (ink) button in `onInk` while it's enabled.
/// Disabled, it leaves the system's dimmed label alone, so a disabled
/// button never shows white or near-black text on the gray disabled fill.
private struct OnInkProminentLabel: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        if isEnabled {
            content.foregroundStyle(DS.Colors.onInk)
        } else {
            content
        }
    }
}

extension View {
    /// Use on every `.borderedProminent` button: white on light ink would be
    /// fine, but on the light dark-mode ink a white label fails (#446).
    func onInkProminentLabel() -> some View {
        modifier(OnInkProminentLabel())
    }
}

// MARK: - Button Styles

/// Primary CTA button for onboarding and full-width actions.
/// Capsule shape, ink background, `onInk` text. Dims when disabled.
struct OnboardingPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DS.Typography.ctaButton)
            .foregroundStyle(DS.Colors.onInk)
            .frame(maxWidth: .infinity)
            .padding(.vertical, DS.Spacing.md)
            .background(configuration.isPressed ? DS.Colors.accent.opacity(0.8) : DS.Colors.accent)
            .clipShape(Capsule())
            .opacity(isEnabled ? 1 : DS.Colors.disabledOpacity)
    }
}
