//
//  AgeSignalGateway.swift
//  KeepInTouch
//
//  A narrow seam over Apple's DeclaredAgeRange so `AgeSignalManager` is testable
//  without a system call. Plain values only. See #554.
//

import Foundation

protocol AgeSignalGateway: Sendable {
    /// Whether a law requires this app to ask for this person's age range.
    /// Throws when the system can't say.
    func isAgeSignalRequired() async throws -> Bool

    /// The person's age range, split at 13, 16 and 18, or nil when they decline.
    /// Call only when `isAgeSignalRequired()` is true.
    func requestAgeRange() async throws -> (lower: Int?, upper: Int?)?
}

/// Whether to ask for the age range, from whatever this iOS version can answer.
/// Apart from the system calls so every version's branch is testable.
enum AgeSignalRule {
    typealias Check = @Sendable () async throws -> Bool

    /// The system can't say whether a law applies.
    struct Unavailable: Error {}

    /// `eligible` is nil where the system can't say (iOS 26.0 and 26.1).
    /// `rangeRequired` is nil where it can't name the duty (26.2 and 26.3), so
    /// eligibility decides there. Eligible alone means some age law applies,
    /// perhaps only its rules on app changes.
    static func isRequired(eligible: Check?, rangeRequired: Check?) async throws -> Bool {
        guard let eligible else { throw Unavailable() }
        guard try await eligible() else { return false }
        guard let rangeRequired else { return true }
        return try await rangeRequired()
    }
}
