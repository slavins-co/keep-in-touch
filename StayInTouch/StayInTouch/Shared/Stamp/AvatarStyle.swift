//
//  AvatarStyle.swift
//  KeepInTouch
//
//  Stamps or round avatars (#518). The choice lives in App Group defaults so
//  the widget reads it without a Core Data fetch; the app injects it into the
//  SwiftUI environment. Unset or unreadable values mean stamps.
//

import SwiftUI

enum AvatarStyle: String, CaseIterable, Codable, Sendable {
    case stamp
    case circle

    var displayName: String {
        switch self {
        case .stamp: "Stamps"
        case .circle: "Circles"
        }
    }
}

struct AvatarStyleStore {
    static let key = "avatarStyle"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = AvatarStyleStore.sharedDefaults) {
        self.defaults = defaults
    }

    static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: AppGroup.identifier) ?? .standard
    }

    var style: AvatarStyle {
        get {
            defaults.string(forKey: Self.key).flatMap(AvatarStyle.init(rawValue:)) ?? .stamp
        }
        nonmutating set {
            defaults.set(newValue.rawValue, forKey: Self.key)
        }
    }
}

extension EnvironmentValues {
    @Entry var avatarStyle: AvatarStyle = .stamp
}
