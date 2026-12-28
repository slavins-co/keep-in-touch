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
    /// The longest the eligibility check may take. The range request has no
    /// limit: it can show Apple's sheet, which waits on a person.
    private let timeout: Duration
    private var hasStarted = false
    private var isSceneActive = true
    private var activationWaiters: [CheckedContinuation<Void, Never>] = []

    init(gateway: AgeSignalGateway, timeout: Duration = .seconds(5)) {
        self.gateway = gateway
        self.timeout = timeout
    }

    /// Call each time the scene becomes active. The first call asks; a later
    /// one only releases a request held while the scene was inactive.
    @discardableResult
    func start() -> Task<Void, Never>? {
        isSceneActive = true
        let waiters = activationWaiters
        activationWaiters = []
        waiters.forEach { $0.resume() }
        guard !hasStarted else { return nil }
        hasStarted = true
        AnalyticsService.track("app.launched")
        return Task {
            await resolve()
            AnalyticsService.setAllowed(state.allowsAnalytics)
        }
    }

    /// Call when the scene stops being active.
    func sceneDidResignActive() {
        isSceneActive = false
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
        // Apple's sheet needs an active scene to show on.
        while !isSceneActive {
            await withCheckedContinuation { activationWaiters.append($0) }
        }
        let range = try? await gateway.requestAgeRange()
        state = range.flatMap { Bracket(lower: $0.lower, upper: $0.upper) }.map(State.resolved) ?? .undetermined
    }

    /// The call's answer, or nil if it throws or outlasts `timeout`. Doesn't wait
    /// for a call that ignores cancellation, as a task group would.
    private func firstAnswer<Value: Sendable>(
        _ call: @escaping @Sendable () async throws -> Value
    ) async -> Value? {
        let (answers, continuation) = AsyncStream.makeStream(of: Value?.self)
        let work = Task { continuation.yield(try? await call()) }
        let timer = Task { [timeout] in
            try? await Task.sleep(for: timeout)
            continuation.yield(nil)
        }
        defer {
            work.cancel()
            timer.cancel()
        }
        for await answer in answers { return answer }
        return nil
    }
}
