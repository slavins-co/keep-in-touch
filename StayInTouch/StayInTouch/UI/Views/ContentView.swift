//
//  ContentView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = OnboardingViewModel()
    @State private var preferredScheme: ColorScheme? = nil
    /// nil until settings are read, so the walkthrough host is never mounted
    /// on a guess and then swapped out.
    @State private var tutorialCompleted: Bool?
    @Environment(\.dependencies) private var dependencies

    var body: some View {
        SwiftUI.Group {
            if viewModel.isLoading {
                // Continues the launch screen while settings load: no spinner.
                DS.Colors.paper
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
            } else if viewModel.isOnboardingCompleted {
                mainTabRoot
                    .transition(.opacity)
            } else {
                OnboardingFlowView(viewModel: viewModel)
                    .transition(.opacity)
            }
        }
        // Cross-fade from onboarding to Home (motion.md); `Motion.fade` with Reduce Motion.
        .motion(Motion.standard, value: viewModel.isOnboardingCompleted, fadeWhenReduced: true)
        .motion(Motion.standard, value: tutorialCompleted, fadeWhenReduced: true)
        .onAppear {
            viewModel.start()
            loadSettings()
            // v1: stamps lastSeenAppVersion. Future versions present cards.
            _ = WhatsNewService.contentToPresent(repository: dependencies.settingsRepository)
        }
        .onReceive(NotificationCenter.default.publisher(for: .settingsDidChange)) { _ in
            loadSettings()
        }
        .onChange(of: viewModel.isOnboardingCompleted) { _, _ in loadSettings() }
        .preferredColorScheme(preferredScheme)
        .errorToast()
    }

    @ViewBuilder
    private var mainTabRoot: some View {
        if tutorialCompleted == true {
            MainTabView()
        } else if tutorialCompleted == false {
            WalkthroughHost(settingsRepository: dependencies.settingsRepository) {
                MainTabView()
            }
        } else {
            // A real view, so `.onAppear` always has something to fire on.
            Color.clear
        }
    }

    /// Single Core Data fetch consumed by every setting-derived view state:
    /// theme, tutorialCompleted flag, and the TipKit gate. Two fetches per
    /// `.settingsDidChange` notification was wasteful.
    private func loadSettings() {
        // #402: never auto-start the tour after onboarding.
        let settings = WalkthroughAutoStart.suppress(repository: dependencies.settingsRepository)
        tutorialCompleted = settings?.tutorialCompleted ?? false
        TutorialTipGate.update(walkthroughCompleted: tutorialCompleted == true)

        switch settings?.theme ?? .system {
        case .dark:   preferredScheme = .dark
        case .light:  preferredScheme = .light
        case .system: preferredScheme = nil
        }
    }
}

#Preview {
    ContentView()
}
