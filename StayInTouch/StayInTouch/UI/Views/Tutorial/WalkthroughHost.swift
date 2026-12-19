//
//  WalkthroughHost.swift
//  KeepInTouch
//
//  Wraps a content view (typically MainTabView) and mounts the tutorial
//  walkthrough overlay above it. The demo PersonDetail (Walkthrough B)
//  is presented in a fullScreenCover with its own nested overlay because
//  `.overlay()` does NOT cover `fullScreenCover` in SwiftUI.
//

import SwiftUI

struct WalkthroughHost<Content: View>: View {
    @StateObject private var coordinator: WalkthroughCoordinator
    @EnvironmentObject private var purchaseManager: PurchaseManager
    private let content: Content

    init(
        settingsRepository: AppSettingsRepository,
        @ViewBuilder content: () -> Content
    ) {
        _coordinator = StateObject(
            wrappedValue: WalkthroughCoordinator(settingsRepository: settingsRepository)
        )
        self.content = content()
    }

    var body: some View {
        content
            .onPreferenceChange(TutorialSectionsKey.self) { [coordinator] sections in
                guard let sections else { return }
                Task { @MainActor in coordinator.updateAvailableAnchors(sections) }
            }
            .overlayPreferenceValue(TutorialAnchorKey.self) { anchors in
                if coordinator.currentStep?.phase == .homeA {
                    WalkthroughOverlayView(coordinator: coordinator, anchors: anchors)
                }
            }
            .fullScreenCover(isPresented: Binding(
                get: { coordinator.isPresentingDemoDetail },
                set: { newValue in
                    // User-initiated dismiss (drag, swipe) — skip walkthrough.
                    if !newValue && coordinator.isPresentingDemoDetail {
                        coordinator.skip()
                    }
                }
            )) {
                // In a NavigationStack like a real person page, so the
                // sample shows the Edit button the Edit step points at (#435).
                // The overlay sits inside the stack, where the anchors are.
                NavigationStack {
                    TutorialPersonDetailHost()
                        // PersonDetailView (inside the host) requires PurchaseManager
                        // from the environment; a fullScreenCover is a separate
                        // presentation context that doesn't reliably inherit it, so
                        // re-inject — matches every other modal in the freemium work.
                        .environmentObject(purchaseManager)
                        .overlayPreferenceValue(TutorialAnchorKey.self) { anchors in
                            if coordinator.currentStep?.phase == .detailB {
                                WalkthroughOverlayView(coordinator: coordinator, anchors: anchors)
                            }
                        }
                }
            }
            .onAppear { coordinator.start() }
    }
}
