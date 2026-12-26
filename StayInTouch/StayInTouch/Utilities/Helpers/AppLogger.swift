//
//  AppLogger.swift
//  KeepInTouch
//
//  Created by Claude Code on 2/3/26.
//

import Foundation
import os

/// Centralized logging utility for the Keep In Touch app
final class AppLogger {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.keepintouch.app"

    // Category-specific loggers
    static let coreData = os.Logger(subsystem: subsystem, category: "CoreData")
    static let notifications = os.Logger(subsystem: subsystem, category: "Notifications")
    static let contacts = os.Logger(subsystem: subsystem, category: "Contacts")
    static let viewModel = os.Logger(subsystem: subsystem, category: "ViewModel")
    static let repository = os.Logger(subsystem: subsystem, category: "Repository")
    static let general = os.Logger(subsystem: subsystem, category: "General")

    // Text in a system log reads "<private>" on an installed build unless it is
    // marked public (#595). These logs are the only record of a failure, so
    // `context` and `message` are public: fixed words and counts only. Ids go in
    // `privateDetail`, which shows only while Xcode is attached.

    /// Log an error with context
    static func logError(_ error: Error, category: os.Logger, context: String, privateDetail: String? = nil) {
        let hidden = [error.localizedDescription, privateDetail].compactMap { $0 }.joined(separator: " ")
        category.error("[\(context, privacy: .public)] Error: \(publicSummary(of: error), privacy: .public) \(hidden, privacy: .private)")
    }

    /// Log a warning
    static func logWarning(_ message: String, category: os.Logger, privateDetail: String? = nil) {
        if let privateDetail {
            category.warning("\(message, privacy: .public) \(privateDetail, privacy: .private)")
        } else {
            category.warning("\(message, privacy: .public)")
        }
    }

    /// Log info
    static func logInfo(_ message: String, category: os.Logger) {
        category.info("\(message, privacy: .public)")
    }

    /// The error's domain and code. Its own description stays private: a system
    /// error can name a file. A `RepositoryError`'s code says only save or
    /// delete, so it is named by its entity and the error it wraps.
    static func publicSummary(of error: Error) -> String {
        switch error {
        case RepositoryError.saveFailed(let entity, let underlying):
            return "save \(entity), \(publicSummary(of: underlying))"
        case RepositoryError.deleteFailed(let entity, _, let underlying):
            return "delete \(entity), \(publicSummary(of: underlying))"
        default:
            let nsError = error as NSError
            return "\(nsError.domain) \(nsError.code)"
        }
    }

    /// Log debug information (only in debug builds)
    static func logDebug(_ message: String, category: os.Logger) {
        #if DEBUG
        category.debug("\(message)")
        #endif
    }
}
