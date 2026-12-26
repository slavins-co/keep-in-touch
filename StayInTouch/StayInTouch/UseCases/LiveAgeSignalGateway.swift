//
//  LiveAgeSignalGateway.swift
//  KeepInTouch
//
//  Thin DeclaredAgeRange adapter behind `AgeSignalGateway`. No decisions here:
//  those are `AgeSignalManager`'s. See #554.
//

import DeclaredAgeRange
import UIKit

struct LiveAgeSignalGateway: AgeSignalGateway {
    // `@concurrent`: `AgeRangeService` isn't Sendable, so it can't be used from
    // the main actor, and a slow system call must not block it.
    @concurrent func isAgeSignalRequired() async throws -> Bool {
        // iOS 26.0 and 26.1 have no way to say whether a law applies.
        guard #available(iOS 26.2, *) else { throw AgeRangeService.Error.notAvailable }
        return try await AgeRangeService.shared.isEligibleForAgeFeatures
    }

    @concurrent func requestAgeRange() async throws -> (lower: Int?, upper: Int?)? {
        guard let presenter = await Self.presenter() else { throw AgeRangeService.Error.notAvailable }
        switch try await AgeRangeService.shared.requestAgeRange(ageGates: 13, 16, 18, in: presenter) {
        case .sharing(let range): return (range.lowerBound, range.upperBound)
        case .declinedSharing: return nil
        @unknown default: return nil
        }
    }

    /// The front-most view controller, for the regions where iOS shows a sheet.
    @MainActor private static func presenter() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var top = scene?.keyWindow?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}
