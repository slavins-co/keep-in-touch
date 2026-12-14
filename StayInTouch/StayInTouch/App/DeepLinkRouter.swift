//
//  DeepLinkRouter.swift
//  KeepInTouch
//

import Combine
import Foundation

@MainActor
final class DeepLinkRouter: ObservableObject {
    static let shared = DeepLinkRouter()

    enum Destination: Equatable {
        case person(UUID)
        case home
        /// Present the Pro paywall (from a widget upsell tap).
        case paywall
    }

    @Published var pending: Destination?
    /// Valid indices of the main TabView (Home, Contacts, Settings); keep in step with
    /// the `.tag(_:)` values in MainTabView. The 27 SDK can crash a TabView whose
    /// selection is not an existing tab, so writes are clamped.
    static let validTabs = 0...2

    @Published var selectedTab: Int = 0 {
        didSet {
            let clamped = min(max(selectedTab, Self.validTabs.lowerBound), Self.validTabs.upperBound)
            if clamped != selectedTab { selectedTab = clamped }
        }
    }

    /// Parse notification userInfo and set the pending destination.
    nonisolated func handleNotification(userInfo: [AnyHashable: Any]) {
        let type = userInfo[NotificationIdentifier.UserInfoKey.type.rawValue] as? String
        if type == NotificationIdentifier.UserInfoValue.person.rawValue,
           let idString = userInfo[NotificationIdentifier.UserInfoKey.personId.rawValue] as? String,
           let id = UUID(uuidString: idString) {
            Task { @MainActor in self.pending = .person(id) }
        } else if type == NotificationIdentifier.UserInfoValue.home.rawValue {
            Task { @MainActor in self.pending = .home }
        }
    }

    /// Translate a `keepintouch://` URL (from a widget tap) into a pending
    /// destination. Unknown or malformed URLs are silently ignored.
    @discardableResult
    func handleURL(_ url: URL) -> Bool {
        guard let route = DeepLinkRoute(url: url) else { return false }
        switch route {
        case .overdue:
            pending = .home
        case .person(let id):
            pending = .person(id)
        case .paywall:
            pending = .paywall
        }
        return true
    }
}
