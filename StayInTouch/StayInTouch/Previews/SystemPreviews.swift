//
//  SystemPreviews.swift
//  KeepInTouch
//
//  Design-audit previews for system surfaces (inventory X1-X30): the walkthrough
//  step card. One preview per drawable state, named
//  "System, X<n> <state>", in inventory order.
//
//  Not drawable (system-rendered or no view in the app): X1-X9 App Intents
//  (dialogs and tiles are drawn by Siri/Shortcuts; no snippet View exists),
//  X10-X19 notifications (system UI; wording is in the report), X22 host and
//  X23 VoiceOver actions (behavior), X24 What's New (no UI built: a gap),
//  X20 TipKit tip (TipView stays empty in a static snapshot: eligibility
//  is async and rules need donations), X30 permission and picker chrome. Merged into existing previews:
//  X25 = Home H34, X26 = Home H36, X27 = Person P15, X28 = Settings S7,
//  X29 = Home H40.
//

#if DEBUG
import SwiftUI

// MARK: - Helpers

/// Home behind the walkthrough overlay at a given step, so the card renders
/// over its real target with the spotlight (P32, #471).
@MainActor
private struct WalkthroughOverHome: View {
    @StateObject private var viewModel: HomeViewModel
    @StateObject private var selection = SelectionCoordinator()
    @StateObject private var coordinator: WalkthroughCoordinator

    init(context: PreviewContext, advances: Int) {
        _viewModel = StateObject(wrappedValue: HomeViewModel(dependencies: context.dependencies))
        let walkthrough = WalkthroughCoordinator(
            settingsRepository: context.dependencies.settingsRepository,
            hapticsEnabled: false
        )
        walkthrough.start()
        for _ in 0..<advances { walkthrough.advance() }
        _coordinator = StateObject(wrappedValue: walkthrough)
    }

    var body: some View {
        TabView {
            HomeView(viewModel: viewModel, selectionCoordinator: selection, recentGroups: [], selectPerson: { _ in })
                .tabItem { Label("Home", systemImage: "house") }
            Text("Contacts").tabItem { Label("Contacts", systemImage: "person.2") }
        }
        .tint(DS.Colors.accent)
        .overlayPreferenceValue(TutorialAnchorKey.self) { anchors in
            WalkthroughOverlayView(coordinator: coordinator, anchors: anchors)
        }
    }
}

// MARK: - Previews

#Preview("System, X21 walkthrough step card") {
    ZStack {
        DS.Colors.sheetOverlay.ignoresSafeArea()
        WalkthroughStepCard(step: .homeOverdue, onPrimary: {}, onSkip: {})
    }
}

#Preview("System, X21 walkthrough over Home, welcome") {
    PreviewHost { context in WalkthroughOverHome(context: context, advances: 0) }
}

#Preview("System, X21 walkthrough over Home, Reach out step") {
    PreviewHost { context in WalkthroughOverHome(context: context, advances: 1) }
}
#endif
