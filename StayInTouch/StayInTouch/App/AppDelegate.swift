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
    /// True when this process launched into the foreground, so launch scheduling
    /// already covers the first `.active`. False for background launches (#370).
    @MainActor static var launchScheduledInForeground = true

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        AppDelegate.launchScheduledInForeground = application.applicationState != .background
        AnalyticsService.initialize()
        AnalyticsService.track("app.launched")
        ContactsChangeObserver.shared.start()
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
            await logConnectionFromNotification(personId: personId)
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

    private func logConnectionFromNotification(personId: UUID) async {
        // Use background context - notification handlers may run off main thread
        let context = CoreDataStack.shared.newBackgroundContext()
        let handler = LogConnectionActionHandler(
            personRepository: CoreDataPersonRepository(context: context),
            touchEventRepository: CoreDataTouchEventRepository(context: context),
            rescheduler: NotificationScheduler.shared,
            mergeBarrier: {
                // The scheduler reads on the view context; wait for the
                // background save to merge into it before rescheduling.
                await CoreDataStack.shared.viewContext.perform {}
            }
        )
        await handler.handle(personId: personId)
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
        try? BGTaskScheduler.shared.submit(request)
    }
}

enum BackgroundTaskIdentifier {
    static let refresh = "com.slavins.keepintouch.refresh"
}
