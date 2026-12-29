//
//  AppDelegate.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import CoreData
import UIKit
import UserNotifications
import BackgroundTasks

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// When launch scheduling ran. A first activation long after it follows a
    /// background launch and needs a fresh schedule (#370). `applicationState`
    /// can't tell the two apart: a scene-based app reads `.background` here on
    /// an ordinary icon launch too.
    @MainActor static var launchScheduledAt = Date()

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        AppDelegate.launchScheduledAt = Date()
        // Only reads the stored choice, here on the main thread. The SDK starts once
        // `AgeSignalManager` allows it (#554).
        AnalyticsService.initialize()
        ContactsChangeObserver.shared.start()
        SiriPeopleObserver.shared.start()
        NotificationScheduler.shared.startObserving()
        UNUserNotificationCenter.current().delegate = self
        registerBackgroundTasks()
        PrivacyOverlayManager.shared.start()
        Task { await NotificationScheduler.shared.scheduleAll() }
        BirthdayCacheRefresher.refreshInBackground()
        return true
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        AnalyticsService.track("notification.tapped")
        let userInfo = response.notification.request.content.userInfo

        if response.actionIdentifier == NotificationIdentifier.actionLogConnection,
           let personIdString = userInfo[NotificationIdentifier.UserInfoKey.personId.rawValue] as? String,
           let personId = UUID(uuidString: personIdString) {
            // Returning from this async method is what tells the system the
            // action is done, so the reschedule inside is awaited first.
            await LogConnectionActionHandler
                .live(stack: .shared, rescheduler: NotificationScheduler.shared)
                .handle(personId: personId)
            return
        }

        // Only forward known fields to prevent untrusted data propagation
        let sanitized: [AnyHashable: Any] = [
            NotificationIdentifier.UserInfoKey.type.rawValue: userInfo[NotificationIdentifier.UserInfoKey.type.rawValue] as? String ?? "",
            NotificationIdentifier.UserInfoKey.personId.rawValue: userInfo[NotificationIdentifier.UserInfoKey.personId.rawValue] as? String ?? "",
            NotificationIdentifier.UserInfoKey.category.rawValue: userInfo[NotificationIdentifier.UserInfoKey.category.rawValue] as? String ?? ""
        ]
        DeepLinkRouter.shared.handleNotification(userInfo: sanitized)
    }

    private func registerBackgroundTasks() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: BackgroundTaskIdentifier.refresh, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            self.handleAppRefresh(task: refreshTask)
        }
        scheduleAppRefresh()
    }

    private func handleAppRefresh(task: BGAppRefreshTask) {
        scheduleAppRefresh()

        let operation = Task {
            await NotificationScheduler.shared.scheduleAll()
            task.setTaskCompleted(success: true)
        }

        task.expirationHandler = {
            operation.cancel()
            task.setTaskCompleted(success: false)
        }
    }

    private func scheduleAppRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: BackgroundTaskIdentifier.refresh)
        request.earliestBeginDate = Calendar.current.date(byAdding: .hour, value: 6, to: Date())
        // `submit(_:)` is deprecated in iOS 27 for `submitTaskRequest(_:)`,
        // which is iOS 27-only and must not run on the main thread (#374).
        // Migrate when the minimum is iOS 27: call the async form off the
        // main actor and log its error.
        try? BGTaskScheduler.shared.submit(request)
    }
}

enum BackgroundTaskIdentifier {
    static let refresh = "com.slavins.keepintouch.refresh"
}
