//
//  NicknameDisplay.swift
//  KeepInTouch
//
//  "Show nicknames" setting (#521). Lives in App Group defaults so widgets
//  and notifications read it without a Core Data fetch; the app injects it
//  into the SwiftUI environment. Unset means on.
//

import SwiftUI

struct NicknameDisplayStore {
    static let key = "showNicknames"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = NicknameDisplayStore.sharedDefaults) {
        self.defaults = defaults
    }

    static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: AppGroup.identifier) ?? .standard
    }

    var showsNicknames: Bool {
        get {
            defaults.object(forKey: Self.key) as? Bool ?? true
        }
        nonmutating set {
            defaults.set(newValue, forKey: Self.key)
        }
    }
}

extension EnvironmentValues {
    @Entry var showsNicknames: Bool = true
}
