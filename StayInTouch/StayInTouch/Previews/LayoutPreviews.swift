//
//  LayoutPreviews.swift
//  KeepInTouch
//
//  Layout previews at the iPhone Duo and iPad geometries (#373). The sizes are
//  shared with LayoutOverflowTests so the canvas and the automated check
//  cover the same widths. Open any preview named "Layout, ..." in the Xcode
//  27.1 canvas; no destination needs to be selected.
//
//  Covered: Home, Person detail, SelectionActionBar (select mode), Home
//  headline. Not yet: Contacts, Onboarding step, Stats. Their screen
//  builders are file-private to their own preview files; widening them is a
//  follow-up.
//

#if DEBUG
import SwiftUI

/// Duo and iPad geometries in points. Apple publishes no Split View width for
/// the Duo; 433 and 469 are measured.
enum LayoutSize: CaseIterable {
    case duoSplitNarrow
    case duoSplitWide
    case duoOuter
    case duoInnerPortrait
    case duoInnerLandscape

    var width: CGFloat {
        switch self {
        case .duoSplitNarrow: 433
        case .duoSplitWide: 469
        case .duoOuter: 466
        case .duoInnerPortrait: 669
        case .duoInnerLandscape: 951
        }
    }

    var height: CGFloat {
        switch self {
        case .duoSplitNarrow, .duoSplitWide: 900
        case .duoOuter: 678
        case .duoInnerPortrait: 951
        case .duoInnerLandscape: 669
        }
    }
}

// MARK: - Home

#Preview("Layout, Home, Duo split 433", traits: .fixedLayout(width: 433, height: 900)) {
    PreviewHost { PreviewHomeScreen(context: $0) }
}

#Preview("Layout, Home, Duo split 469", traits: .fixedLayout(width: 469, height: 900)) {
    PreviewHost { PreviewHomeScreen(context: $0) }
}

#Preview("Layout, Home, Duo outer 466x678", traits: .fixedLayout(width: 466, height: 678)) {
    PreviewHost { PreviewHomeScreen(context: $0) }
}

#Preview("Layout, Home, Duo inner 669x951", traits: .fixedLayout(width: 669, height: 951)) {
    PreviewHost { PreviewHomeScreen(context: $0) }
}

#Preview("Layout, Home, Duo inner landscape 951x669", traits: .fixedLayout(width: 951, height: 669)) {
    PreviewHost { PreviewHomeScreen(context: $0) }
}

// MARK: - Person detail

@MainActor
private func layoutDetail() -> some View {
    let built = PreviewStore.kateDetail()
    return PreviewHost(specs: []) { _ in
        NavigationStack {
            PersonDetailView(person: built.0, mode: .preview(built.1))
        }
    }
}

#Preview("Layout, Detail, Duo split 433", traits: .fixedLayout(width: 433, height: 900)) {
    layoutDetail()
}

#Preview("Layout, Detail, Duo outer 466x678", traits: .fixedLayout(width: 466, height: 678)) {
    layoutDetail()
}

#Preview("Layout, Detail, Duo inner landscape 951x669", traits: .fixedLayout(width: 951, height: 669)) {
    layoutDetail()
}

// MARK: - Selection bar and headline

#Preview("Layout, Selection bar, Duo split 433", traits: .fixedLayout(width: 433, height: 160)) {
    VStack(spacing: 0) {
        SelectionActionBar(count: 3, onCommit: {})
        SelectionActionBar(count: 0, onCommit: {})
        SelectionActionBar(count: 12, isEditingBatch: true, onCommit: {})
    }
}

#Preview("Layout, Selection bar, AX5, Duo split 433", traits: .fixedLayout(width: 433, height: 420)) {
    VStack(spacing: 0) {
        SelectionActionBar(count: 0, onCommit: {})
        SelectionActionBar(count: 12, isEditingBatch: true, onCommit: {})
    }
    .environment(\.dynamicTypeSize, .accessibility5)
}

#Preview("Layout, Headline, Duo split 433", traits: .fixedLayout(width: 433, height: 180)) {
    HomeHeadlineBlock(headline: "3 people are past due", subline: "Maximiliana Longname-Fixture is next")
        .padding()
}
#endif
