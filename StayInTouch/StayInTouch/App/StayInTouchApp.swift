//
//  StayInTouchApp.swift
//  KeepInTouch
//
//  Created by Bradley Slavin on 2/2/26.
//

import CoreData
import SwiftUI
import TipKit

@main
struct KeepInTouchApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let coreDataStack: CoreDataStack
    private let isUITesting: Bool
    @StateObject private var purchaseManager: PurchaseManager
    @State private var showMigrationAlert = false
    /// Goes up when all data is erased (#536): a new root means every screen
    /// and view model starts over, at onboarding.
    @State private var rootGeneration = 0
    @Environment(\.scenePhase) private var scenePhase
    @State private var foregroundTracker = ForegroundActivationTracker()
    @AppStorage(AvatarStyleStore.key, store: AvatarStyleStore.sharedDefaults) private var avatarStyle: AvatarStyle = .stamp
    @AppStorage(NicknameDisplayStore.key, store: NicknameDisplayStore.sharedDefaults) private var showsNicknames = true

    init() {
        // TipKit needs to be configured BEFORE any tip can render. The
        // `walkthroughCompleted` gate parameter is synced from AppSettings
        // in `ContentView.loadSettings()` once Core Data is up, so we don't
        // duplicate the fetch on the cold-launch critical path here.
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains(StoreScreenshotSeeder.launchArgument) {
            Tips.hideAllTipsForTesting()
        }
        #endif
        try? Tips.configure([
            .displayFrequency(.immediate),
            TipsDatastore.location(),
        ])

        // `.shared` is already the in-memory store under `-uiTesting` (#440).
        let isUITesting = ProcessInfo.processInfo.arguments.contains(CoreDataStack.uiTestingArgument)
        let stack = CoreDataStack.shared
        self.isUITesting = isUITesting
        self.coreDataStack = stack

        #if DEBUG && targetEnvironment(simulator)
        // App Store screenshots (#65): before anything reads the store.
        StoreScreenshotSeeder.runIfRequested(stack: stack)
        #endif

        // Pro entitlement source of truth, bound to the same store the app uses
        // (so it reads the correct grandfather flag, including under UI testing).
        _purchaseManager = StateObject(wrappedValue: PurchaseManager(
            gateway: LiveStoreKitGateway(),
            settingsRepository: CoreDataAppSettingsRepository(context: stack.viewContext)
        ))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .id(rootGeneration)
                .environment(\.managedObjectContext, coreDataStack.viewContext)
                .environment(\.dependencies, AppDependencies(context: coreDataStack.viewContext))
                .environmentObject(purchaseManager)
                .environment(\.avatarStyle, avatarStyle)
                .environment(\.showsNicknames, showsNicknames)
                .task {
                    // Start StoreKit entitlement loading + the updates listener.
                    // Skipped under UI testing to keep launch smoke tests hermetic.
                    if !isUITesting { purchaseManager.start() }
                }
                .onAppear {
                    if coreDataStack.migrationFailed {
                        showMigrationAlert = true
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .coreDataMigrationFailed)) { _ in
                    showMigrationAlert = true
                }
                .onReceive(NotificationCenter.default.publisher(for: .dataDidErase)) { _ in
                    rootGeneration += 1
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                    purchaseManager.appWillEnterForeground()
                }
                .onOpenURL { url in
                    DeepLinkRouter.shared.handleURL(url)
                }
                .onChange(of: scenePhase, initial: true) { _, newPhase in
                    // Scene-based apps never get applicationWillEnterForeground,
                    // so the foreground re-arm runs here (#370).
                    guard foregroundTracker.shouldRearm(
                        on: newPhase,
                        sinceLaunchSchedule: Date().timeIntervalSince(AppDelegate.launchScheduledAt)
                    ) else { return }
                    AnalyticsService.track("app.foregrounded")
                    Task { await NotificationScheduler.shared.scheduleAll() }
                    BirthdayCacheRefresher.refreshInBackground()
                }
                .alert(
                    coreDataStack.canReset ? "Data update required" : "App update required",
                    isPresented: $showMigrationAlert
                ) {
                    if coreDataStack.canReset {
                        Button("Reset app data", role: .destructive) {
                            coreDataStack.resetStore()
                        }
                        Button("Cancel", role: .cancel) { }
                    } else {
                        Button("OK", role: .cancel) { }
                    }
                } message: {
                    if coreDataStack.canReset {
                        Text("Your data couldn't be loaded. You can reset the app to start fresh, or cancel and email kit@slavins.co for help.")
                    } else {
                        Text("This version can't open your data. Update the app, or email kit@slavins.co for help.")
                    }
                }
        }
    }
}
