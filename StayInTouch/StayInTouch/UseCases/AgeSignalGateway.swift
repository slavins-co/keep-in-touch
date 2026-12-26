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
