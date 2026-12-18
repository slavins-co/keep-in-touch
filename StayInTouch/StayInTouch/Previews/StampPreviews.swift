//
//  StampPreviews.swift
//  KeepInTouch
//
//  The stamp (#450, P4) and its spacing sheet, the sign-off gate for the
//  stamp PR (Decision 5). One preview per file in `StampSheet/`, so each
//  renders as index 0: 0 sizes (24, 28, 36, 64, 72; initials and photo),
//  1 the eight fields, 2 Home rows with 2-line names, 3 recent-group and
//  select chips, 4 bulk log sheet chips at 24 and 36 with the corner remove
//  badge, 5 onboarding picker rows, 6 Paused and Snoozed rows.
//  Render each in light, dark and AX 5. Rows, chips and the bulk sheet are
//  the production views; the onboarding picker is drawn to DESIGN.md's
//  spacing (PR-18 builds it). People are obviously fake fixtures; the photo
//  is a drawn stand-in.
//

#if DEBUG
import SwiftUI
import UIKit

// MARK: - Fixtures

enum StampSheet {
    static func person(
        _ name: String,
        hex: String,
        daysSince: Int? = 20,
        paused: Bool = false,
        snoozedDays: Int? = nil
    ) -> Person {
        let now = Date()
        let calendar = Calendar.current
        return Person(
            identity: Person.Identity(
                id: UUID(),
                displayName: name,
                nickname: nil,
                initials: InitialsBuilder.initials(for: name),
                avatarColor: hex
            ),
            cadenceId: UUID(),
            groupIds: [],
            isPaused: paused,
            isTracked: true,
            birthday: nil,
            touchState: Person.TouchState(
                lastTouchAt: daysSince.flatMap { calendar.date(byAdding: .day, value: -$0, to: now) },
                lastTouchMethod: .text,
                nextTouchNotes: nil,
                snoozedUntil: snoozedDays.flatMap { calendar.date(byAdding: .day, value: $0, to: now) },
                cadenceAddedAt: nil
            ),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: now, modifiedAt: now, sortOrder: 0)
        )
    }

    static let kate = person("Kate Bell", hex: "#AA96DA", daysSince: 23)
    static let max = person(PreviewFixtures.longName, hex: "#4ECDC4", daysSince: 41)
    static let wide = person("Wilhelmina Wolcott-Worthington", hex: "#FFD93D", daysSince: 31)
    static let mom = person("Mom", hex: "#FF6B6B", daysSince: 3)
    static let anna = person("Anna Haro", hex: "#FCBAD3", daysSince: 12)
    static let hank = person("Hank M. Zakroff", hex: "#F38181", daysSince: 4)
    static let paused = person("David Taylor", hex: "#FCBAD3", daysSince: 30, paused: true)
    static let snoozed = person("Fixture Snoozed Person", hex: "#95E1D3", daysSince: 20, snoozedDays: 5)

    /// An obviously fake portrait: a drawn silhouette on a gradient.
    static let photo: Image = standIn(CGSize(width: 120, height: 150))
    /// Square, like a Contacts thumbnail: it must stay inside the field.
    static let squarePhoto: Image = standIn(CGSize(width: 150, height: 150))

    private static func standIn(_ size: CGSize) -> Image {
        let image = UIGraphicsImageRenderer(size: size).image { context in
            let colors = [UIColor(Color(hex: "B9C7D6")).cgColor, UIColor(Color(hex: "6F7F92")).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            }
            let symbol = UIImage(systemName: "person.fill")?
                .withTintColor(UIColor(Color(hex: "3A4250")), renderingMode: .alwaysOriginal)
            symbol?.draw(in: CGRect(x: size.width / 2 - 50, y: size.height - 120, width: 100, height: 130))
        }
        return Image(uiImage: image)
    }

    static func status(_ person: Person, daysUntilDue: Int?, status: ContactStatus) -> ContactRowStatus {
        ContactRowStatus(
            status: status,
            daysUntilDue: daysUntilDue,
            daysSinceLogged: 20,
            isPaused: person.isPaused,
            isSnoozed: person.snoozedUntil != nil
        )
    }
}

struct StampSheetLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(DS.Typography.sectionLabel)
            .foregroundStyle(DS.Colors.secondaryText)
            // Sheet commentary, not app UI: kept small so AX 5 renders
            // show the rows.
            .dynamicTypeSize(...DynamicTypeSize.large)
    }
}

// MARK: - 0, 1: the stamp

struct StampSizesSheet: View {
    let sizes: [CGFloat] = [24, 28, 36, 64, 72]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                StampSheetLabel("Initials")
                HStack(alignment: .bottom, spacing: 16) {
                    ForEach(sizes, id: \.self) { width in
                        VStack(spacing: 6) {
                            StampView(initials: "KB", colorHex: "#AA96DA", width: width)
                            Text("\(Int(width))").font(.caption).foregroundStyle(DS.Colors.secondaryText)
                        }
                    }
                }
                StampSheetLabel("Photo: portrait, then square (a Contacts thumbnail)")
                HStack(alignment: .bottom, spacing: 16) {
                    ForEach(sizes, id: \.self) { width in
                        StampView(initials: "KB", colorHex: "#AA96DA", width: width, photo: StampSheet.photo)
                    }
                }
                HStack(alignment: .bottom, spacing: 16) {
                    ForEach(sizes, id: \.self) { width in
                        StampView(initials: "KB", colorHex: "#AA96DA", width: width, photo: StampSheet.squarePhoto)
                    }
                }
                StampSheetLabel("Widest pairs and CJK, 36 pt")
                HStack(spacing: 16) {
                    ForEach(["KB", "MW", "WW", "M", "山田"], id: \.self) { initials in
                        StampView(initials: initials, colorHex: "#FFD93D", width: 36)
                    }
                }
                StampSheetLabel("Caps: rows 36 at Large to 52; detail 96")
                HStack(alignment: .bottom, spacing: 16) {
                    StampView(initials: "KB", colorHex: "#4ECDC4", width: StampSize.row.base)
                    StampView(initials: "KB", colorHex: "#4ECDC4", width: StampSize.row.cap)
                    StampView(initials: "KB", colorHex: "#4ECDC4", width: StampSize.detail.cap)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(DS.Colors.paper)
    }
}

struct StampFieldsSheet: View {
    let ratios = ["7.1 / 6.3", "7.3 / 6.3", "7.1 / 6.3", "8.0 / 6.4", "6.6 / 6.1", "5.5 / 5.9", "5.7 / 6.0", "5.9 / 6.0"]
    let names = ["coral", "rose", "pink", "lilac", "sky", "teal", "green", "amber"]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                StampSheetLabel("Muted fields, initials contrast light / dark")
                ForEach(Array(StampFields.fields.enumerated()), id: \.offset) { index, entry in
                    HStack(spacing: StampSpacing.toTextInRows) {
                        StampView(initials: "KB", colorHex: entry.key, width: 36)
                        Text(names[index]).font(.body)
                        Spacer()
                        Text(ratios[index]).font(.body.monospacedDigit()).foregroundStyle(DS.Colors.secondaryText)
                    }
                }
            }
            .padding(24)
        }
        .background(DS.Colors.paper)
    }
}

// MARK: - 2: Home rows

struct StampHomeRowsSheet: View {
    var body: some View {
        List {
            Section {
                RegisterRow(person: StampSheet.kate, rowStatus: StampSheet.status(StampSheet.kate, daysUntilDue: -9, status: .overdue), groups: [])
                RegisterRow(person: StampSheet.max, rowStatus: StampSheet.status(StampSheet.max, daysUntilDue: -11, status: .overdue), groups: [])
                RegisterRow(person: StampSheet.wide, rowStatus: StampSheet.status(StampSheet.wide, daysUntilDue: 0, status: .overdue), groups: [])
                RegisterRow(person: StampSheet.mom, rowStatus: StampSheet.status(StampSheet.mom, daysUntilDue: 4, status: .onTrack), groups: [])
            } header: {
                StampSheetLabel("Home rows: 36 pt stamp, 14 pt to the name, top level with the first line's cap height")
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(DS.Colors.paper)
    }
}

// MARK: - 3: recent-group and select chips

struct StampChipsSheet: View {
    let people = [StampSheet.kate, StampSheet.max, StampSheet.mom, StampSheet.anna, StampSheet.hank]
    var body: some View {
        let byId = Dictionary(uniqueKeysWithValues: people.map { ($0.id, $0) })
        VStack(alignment: .leading, spacing: 16) {
            RecentGroupsSection(
                groups: [
                    RecentGroup(id: UUID(), personIds: people.prefix(3).map(\.id), createdAt: Date()),
                    RecentGroup(id: UUID(), personIds: people.map(\.id), createdAt: Date()),
                    RecentGroup(id: UUID(), personIds: [StampSheet.anna.id], createdAt: Date()),
                ],
                peopleById: byId,
                onSelect: { _ in }
            )
            VStack(alignment: .leading, spacing: 0) {
                StampSheetLabel("Select mode: 14 pt from the check to the stamp")
                    .padding(.horizontal, 24)
                List {
                    RegisterRow(person: StampSheet.kate, rowStatus: StampSheet.status(StampSheet.kate, daysUntilDue: -9, status: .overdue), groups: [], isSelected: true)
                    RegisterRow(person: StampSheet.max, rowStatus: StampSheet.status(StampSheet.max, daysUntilDue: -11, status: .overdue), groups: [], isSelected: false)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            Spacer()
        }
        .background(DS.Colors.paper)
    }
}

// MARK: - 4: bulk log sheet chips

struct StampBulkChipsSheet: View {
    let people = [StampSheet.kate, StampSheet.max, StampSheet.wide, StampSheet.mom]
    var body: some View {
        List {
            Section {
                SelectedAvatarChips(people: people, onRemove: { _ in }, stampWidth: 24)
                    .listRowInsets(EdgeInsets())
            } header: {
                StampSheetLabel("24 pt stamps")
            }
            Section {
                SelectedAvatarChips(people: people, onRemove: { _ in })
                    .listRowInsets(EdgeInsets())
            } header: {
                StampSheetLabel("36 pt stamps (signed off)")
            }
        }
        .listStyle(.insetGrouped)
    }
}

// MARK: - 5: onboarding picker

struct StampPickerSheet: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let rows: [(Person, Bool)] = [
        (StampSheet.kate, true), (StampSheet.max, true), (StampSheet.wide, false),
        (StampSheet.anna, false), (StampSheet.hank, true),
    ]
    var body: some View {
        List {
            Section {
                ForEach(rows, id: \.0.id) { person, selected in
                    HStack(alignment: .firstTextBaseline, spacing: StampSpacing.toTextInRows) {
                        nameBlock(person)
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(selected ? DS.Colors.ink : DS.Colors.secondaryText)
                    }
                    .frame(minHeight: 44)
                }
            } header: {
                StampSheetLabel("Onboarding picker: 24 pt stamp, 14 pt to the name (drawn to spec; PR-18 builds it)")
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(DS.Colors.paper)
    }

    /// Stamp beside the name, level with its cap height; above it, 8 pt,
    /// at accessibility sizes (DESIGN.md Stamp spacing).
    @ViewBuilder
    private func nameBlock(_ person: Person) -> some View {
        let stamp = StampView(initials: person.initials, colorHex: person.avatarColor, width: StampSize.picker.base)
        let name = Text(person.displayName).font(.body)
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: StampSpacing.aboveNameAtAccessibilitySizes) {
                stamp
                name
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: StampSpacing.toTextInRows) {
                stamp.stampFirstLineGuide(
                    capHeight: StampLayout.capHeight(of: .body, serif: false, weight: .regular, at: dynamicTypeSize)
                )
                name.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

// MARK: - 6: Paused and Snoozed rows

struct StampPausedSnoozedSheet: View {
    var body: some View {
        List {
            Section {
                RegisterRow(person: StampSheet.paused, rowStatus: StampSheet.status(StampSheet.paused, daysUntilDue: nil, status: .onTrack), groups: [])
            } header: {
                StampSheetLabel("Paused")
            }
            Section {
                RegisterRow(person: StampSheet.snoozed, rowStatus: StampSheet.status(StampSheet.snoozed, daysUntilDue: nil, status: .onTrack), groups: [])
            } header: {
                StampSheetLabel("Snoozed")
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(DS.Colors.paper)
    }
}

// MARK: - Circle mode (#518)

private struct AvatarStyleSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(AvatarStyle.allCases, id: \.self) { style in
                VStack(alignment: .leading, spacing: 8) {
                    StampSheetLabel(style.displayName)
                    HStack(alignment: .bottom, spacing: 16) {
                        StampView(initials: "KB", colorHex: "#AA96DA", width: 36)
                        StampView(initials: "KB", colorHex: "#AA96DA", width: 36, photo: StampSheet.photo)
                        StampView(initials: "WW", colorHex: "#FFD93D", width: 64)
                        StampView(initials: "KB", colorHex: "#4ECDC4", width: 64, photo: StampSheet.squarePhoto)
                    }
                    CancelledStampView(
                        cnIdentifier: nil,
                        displayName: "Kate Bell",
                        avatarColor: "#AA96DA",
                        width: 64,
                        postmark: PostmarkContent(method: "TEXT", date: "NOV 21")
                    )
                }
                .environment(\.avatarStyle, style)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(DS.Colors.paper)
    }
}

#Preview("Avatar style, light") {
    AvatarStyleSheet().preferredColorScheme(.light)
}

#Preview("Avatar style, dark") {
    AvatarStyleSheet().preferredColorScheme(.dark)
}

#endif
