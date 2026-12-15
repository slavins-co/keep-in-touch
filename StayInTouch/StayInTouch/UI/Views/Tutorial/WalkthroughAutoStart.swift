//
//  WalkthroughAutoStart.swift
//  KeepInTouch
//
//  #402: the walkthrough no longer starts by itself after onboarding.
//  `ContentView` mounts `WalkthroughHost` (which starts the tour on appear)
//  whenever `tutorialCompleted == false`, and that was the default for every
//  fresh install. The only way to start the tour now is Settings > Replay
//  Tutorial, which flips `tutorialCompleted` back to false.
//
//  So: once onboarding is done, a user who has never seen the tour
//  (`tutorialVersion == nil`) is stamped as completed. Replay still works
//  because it only flips `tutorialCompleted` and leaves the stamped version.
//

import Foundation

@MainActor
enum WalkthroughAutoStart {
    /// Stamps `tutorialCompleted` + `tutorialVersion` for a user who finished
    /// onboarding without ever running the tour (fresh installs and builds
    /// that predate this change). Returns the settings as persisted.
    @discardableResult
    static func suppress(repository: AppSettingsRepository) -> AppSettings? {
        guard var settings = repository.fetch() else { return nil }
        guard settings.onboardingCompleted,
              !settings.tutorialCompleted,
              settings.tutorialVersion == nil else { return settings }
        settings.tutorialCompleted = true
        settings.tutorialVersion = WalkthroughCoordinator.currentVersion
        do {
            try repository.save(settings)
        } catch {
            // Save failed: log it, and still return the stamped settings so
            // the caller does not auto-start the tour this launch. The stamp
            // stays pending on the context until a later save succeeds.
            AppLogger.logError(error, category: AppLogger.viewModel, context: "WalkthroughAutoStart.suppress")
        }
        return settings
    }
}
