//
//  TouchMethod.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import Foundation

enum TouchMethod: String, CaseIterable, Codable, Sendable {
    case text = "Text"
    case call = "Call"
    case irl = "IRL"
    case email = "Email"
    case facetime = "FaceTime"
    case other = "Other"

    /// User-facing name. `rawValue` is persisted and stays unchanged (#407).
    var displayName: String {
        switch self {
        case .irl: return "In person"
        default: return rawValue
        }
    }
}
