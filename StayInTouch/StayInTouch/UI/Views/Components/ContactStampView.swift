//
//  ContactStampView.swift
//  KeepInTouch
//
//  A person's stamp in the app (#450): `StampView` with the contact photo
//  when there is one. The photo is fetched on demand by `cnIdentifier` and
//  kept only in an in-memory cache, never stored (I34). Hidden from
//  VoiceOver (I57).
//

import SwiftUI
import UIKit

struct ContactStampView: View {
    let cnIdentifier: String?
    let displayName: String
    var avatarColor: String = ""
    var width: CGFloat = StampSize.row.base

    @State private var image: UIImage?

    var body: some View {
        StampView(
            initials: InitialsBuilder.initials(for: displayName),
            colorHex: avatarColor,
            width: width,
            photo: image.map { Image(uiImage: $0) }
        )
        .task(id: cnIdentifier) {
            let loaded = await loadImage()
            // A superseded load (the identifier changed meanwhile) must not
            // overwrite the newer photo.
            guard !Task.isCancelled else { return }
            image = loaded
        }
    }

    private func loadImage() async -> UIImage? {
        guard let cnIdentifier else { return nil }

        if let cached = ContactPhotoCache.image(for: cnIdentifier) {
            return cached
        }

        return await Task.detached(priority: .utility) {
            guard let data = ContactsFetcher.fetchThumbnailImageData(identifier: cnIdentifier),
                  let uiImage = UIImage(data: data) else {
                return nil
            }
            ContactPhotoCache.setImage(uiImage, for: cnIdentifier)
            return uiImage
        }.value
    }
}

enum ContactPhotoCache {
    // NSCache is documented thread-safe by Apple; not formally Sendable.
    nonisolated(unsafe) private static let shared = NSCache<NSString, UIImage>()

    static func image(for identifier: String) -> UIImage? {
        shared.object(forKey: identifier as NSString)
    }

    static func setImage(_ image: UIImage, for identifier: String) {
        shared.setObject(image, forKey: identifier as NSString)
    }

    static func clear() {
        shared.removeAllObjects()
    }
}

/// The X that takes a person out of a batch (DESIGN.md Stamp spacing, "The
/// remove badge"): `xmark.circle.fill` at 16 pt, the xmark in paper and the
/// circle in secondary text, a 1.5 pt ring in the chip's ground, centered on
/// the stamp's top-trailing corner with a 44 pt hit area. Neutral, never red:
/// removing someone from a batch isn't destructive.
struct StampRemoveBadge: View {
    let fullName: String
    let action: () -> Void

    /// Fixed, not scaled: the badge's glyph, ring and 44 pt hit area are
    /// one geometry tied to the stamp (DESIGN.md, the remove badge). At
    /// accessibility sizes the chips become a list with its own badge.
    static let glyphSize: CGFloat = 16
    static let ringWidth: CGFloat = 1.5
    static let hitSize: CGFloat = 44

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: Self.glyphSize))
                .symbolRenderingMode(.palette)
                .foregroundStyle(DS.Colors.paper, DS.Colors.secondaryText)
                .background(
                    Circle()
                        .fill(DS.Colors.secondaryGroupedBackground)
                        .padding(-Self.ringWidth)
                )
                .frame(width: Self.hitSize, height: Self.hitSize)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Self.accessibilityLabel(for: fullName))
    }

    nonisolated static func accessibilityLabel(for fullName: String) -> String {
        "Remove \(fullName)"
    }
}

extension View {
    /// Pins a remove badge's center to this view's top-trailing corner.
    func stampRemoveBadge(fullName: String, action: @escaping () -> Void) -> some View {
        overlay(alignment: .topTrailing) {
            StampRemoveBadge(fullName: fullName, action: action)
                .alignmentGuide(.top) { $0[VerticalAlignment.center] }
                .alignmentGuide(.trailing) { $0[HorizontalAlignment.center] }
        }
    }

    /// Aligns a stamp's top with the cap height of the first line of the
    /// text beside it, in an `HStack(alignment: .firstTextBaseline)`, so the
    /// stamp stays level with the name as it wraps (DESIGN.md Stamp spacing).
    func stampFirstLineGuide(capHeight: CGFloat) -> some View {
        alignmentGuide(.firstTextBaseline) { $0[.top] + capHeight }
    }
}

extension VerticalAlignment {
    private enum StampCenter: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat {
            context[VerticalAlignment.center]
        }
    }

    /// A row's stamp center, so a leading control (the select check) lines
    /// up with the stamp rather than with the whole row.
    static let stampCenter = VerticalAlignment(StampCenter.self)
}

enum StampLayout {
    /// The cap height of a system text style at a Dynamic Type size, in the
    /// serif design when asked (row names are New York title3 semibold).
    static func capHeight(
        of style: UIFont.TextStyle,
        serif: Bool,
        weight: UIFont.Weight,
        at size: DynamicTypeSize
    ) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
        let base = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits)
        var descriptor = base.fontDescriptor.addingAttributes([
            .traits: [UIFontDescriptor.TraitKey.weight: weight]
        ])
        if serif, let serifDescriptor = descriptor.withDesign(.serif) {
            descriptor = serifDescriptor
        }
        return UIFont(descriptor: descriptor, size: base.pointSize).capHeight
    }
}
