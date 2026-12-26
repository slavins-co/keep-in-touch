//
//  AgeSignalManager.swift
//  KeepInTouch
//
//  Asks for the platform's age signal once per launch, only where a law
//  requires it, and tells analytics whether they may run (#554).
//
//  The answer lives in memory for this launch. Never store, log, export or send
//  it: Texas requires it deleted once checked, and California bars sharing it.
//

import Foundation

@MainActor
final class AgeSignalManager {
    /// Not `Codable` or string-backed on purpose, so it can't be saved by accident.
    enum Bracket: Equatable {
        case under13, from13To15, from16To17, adult

        /// Nil when the range is empty or contradicts itself. Otherwise the
        /// lowest age it allows decides, so an unusual range is never adult.
        init?(lower: Int?, upper: Int?) {
            if lower == nil, upper == nil { return nil }
            if let lower, let upper, upper < lower { return nil }
            switch lower ?? 0 {
            case 18...: self = .adult
            case 16...: self = .from16To17
            case 13...: self = .from13To15
            default: self = .under13
            }
        }
    }

    enum State: Equatable {
        case pending
        case notRequired
        case resolved(Bracket)
        /// Declined, failed or too slow. Never treated as adult.
        case undetermined

        var allowsAnalytics: Bool { self == .notRequired || self == .resolved(.adult) }
    }

    private(set) var state: State = .pending
    private let gateway: AgeSignalGateway
    /// The longest either system call may take.
    private let timeout: Duration
    private var hasStarted = false

    init(gateway: AgeSignalGateway, timeout: Duration = .seconds(5)) {
        self.gateway = gateway
        self.timeout = timeout
    }

    /// Call when the scene becomes active; only the first call does anything.
    @discardableResult
    func start() -> Task<Void, Never>? {
        guard !hasStarted else { return nil }
        hasStarted = true
        AnalyticsService.track("app.launched")
        return Task {
            await resolve()
            AnalyticsService.setAllowed(state.allowsAnalytics)
        }
    }

    func resolve() async {
        let gateway = gateway
        guard let isRequired = await firstAnswer({ try await gateway.isAgeSignalRequired() }) else {
            state = .undetermined
            return
        }
        guard isRequired else {
            state = .notRequired
            return
        }
        let range = await firstAnswer { try await gateway.requestAgeRange() } ?? nil
        state = range.flatMap { Bracket(lower: $0.lower, upper: $0.upper) }.map(State.resolved) ?? .undetermined
    }

    /// The call's answer, or nil if it throws or outlasts `timeout`. A late call
    /// is left to finish, not cancelled: iOS may still be showing its sheet, and
    /// the answer it caches is what the next launch gets. This launch ignores it.
    private func firstAnswer<Value: Sendable>(
        _ call: @escaping @Sendable () async throws -> Value
    ) async -> Value? {
        let (answers, continuation) = AsyncStream.makeStream(of: Value?.self)
        Task { continuation.yield(try? await call()) }
        let timer = Task { [timeout] in
            try? await Task.sleep(for: timeout)
            continuation.yield(nil)
        }
        defer { timer.cancel() }
        for await answer in answers { return answer }
        return nil
    }
}
