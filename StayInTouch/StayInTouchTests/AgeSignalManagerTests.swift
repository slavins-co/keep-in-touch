//
//  AgeSignalManagerTests.swift
//  StayInTouchTests
//
//  The platform age signal (#554): asked for only where required, unknown is
//  never adult, and nothing about age is stored.
//

import CoreData
import XCTest
@testable import StayInTouch

private struct Failure: Error {}

/// Not required unless a test says otherwise, like an unregulated region.
private final class FakeAgeSignalGateway: AgeSignalGateway, @unchecked Sendable {
    typealias Range = (lower: Int?, upper: Int?)

    private let required: @Sendable () async throws -> Bool
    private let range: @Sendable () async throws -> Range?
    private let lock = NSLock()
    private var _requestCount = 0

    init(
        required: @escaping @Sendable () async throws -> Bool = { false },
        range: @escaping @Sendable () async throws -> Range? = { throw Failure() }
    ) {
        self.required = required
        self.range = range
    }

    var requestCount: Int { lock.withLock { _requestCount } }

    func isAgeSignalRequired() async throws -> Bool { try await required() }

    func requestAgeRange() async throws -> Range? {
        lock.withLock { _requestCount += 1 }
        return try await range()
    }
}

@MainActor
final class AgeSignalManagerTests: XCTestCase {
    private typealias Bracket = AgeSignalManager.Bracket
    private typealias State = AgeSignalManager.State

    /// Runs one launch and returns the only state it reported.
    private func resolve(_ gateway: FakeAgeSignalGateway, timeout: Duration = .seconds(5)) async -> State {
        let manager = AgeSignalManager(gateway: gateway, timeout: timeout)
        XCTAssertEqual(manager.state, .pending)
        await manager.resolve()
        return manager.state
    }

    // MARK: - Rules

    func test_bracket_mapsTheFourRanges() {
        XCTAssertEqual(Bracket(lower: nil, upper: 12), .under13)
        XCTAssertEqual(Bracket(lower: 13, upper: 15), .from13To15)
        XCTAssertEqual(Bracket(lower: 16, upper: 17), .from16To17)
        XCTAssertEqual(Bracket(lower: 18, upper: nil), .adult)
    }

    /// A region can use its own gates. A range that starts below 18 is never adult.
    func test_bracket_oddValues() {
        XCTAssertEqual(Bracket(lower: -1, upper: nil), .under13)
        XCTAssertEqual(Bracket(lower: nil, upper: 17), .under13)
        XCTAssertEqual(Bracket(lower: 15, upper: 30), .from13To15)
        XCTAssertEqual(Bracket(lower: 17, upper: nil), .from16To17)
        XCTAssertEqual(Bracket(lower: 21, upper: nil), .adult)
        XCTAssertNil(Bracket(lower: nil, upper: nil), "An empty range says nothing")
        XCTAssertNil(Bracket(lower: 18, upper: 12), "A contradictory range says nothing")
    }

    func test_allowsAnalytics_onlyWhenNotRequiredOrAdult() {
        XCTAssertTrue(State.notRequired.allowsAnalytics)
        XCTAssertTrue(State.resolved(.adult).allowsAnalytics)
        for state: State in [
            .pending, .undetermined, .resolved(.under13), .resolved(.from13To15), .resolved(.from16To17),
        ] {
            XCTAssertFalse(state.allowsAnalytics, "\(state)")
        }
    }

    // MARK: - Flow

    func test_notRequired_neverRequestsTheRange() async {
        let gateway = FakeAgeSignalGateway()
        let state = await resolve(gateway)
        XCTAssertEqual(state, .notRequired)
        XCTAssertEqual(gateway.requestCount, 0, "No request where no law requires one")
    }

    func test_required_resolvesTheBracket() async {
        let minor = await resolve(FakeAgeSignalGateway(required: { true }, range: { (16, 17) }))
        XCTAssertEqual(minor, .resolved(.from16To17))
        let adult = await resolve(FakeAgeSignalGateway(required: { true }, range: { (18, nil) }))
        XCTAssertEqual(adult, .resolved(.adult))
    }

    func test_eligibilityError_isUndetermined_andNeverRequests() async {
        let gateway = FakeAgeSignalGateway(required: { throw Failure() })
        let state = await resolve(gateway)
        XCTAssertEqual(state, .undetermined)
        XCTAssertEqual(gateway.requestCount, 0)
    }

    func test_declineErrorAndEmptyRange_areUndetermined() async {
        for gateway in [
            FakeAgeSignalGateway(required: { true }, range: { nil }),
            FakeAgeSignalGateway(required: { true }, range: { throw Failure() }),
            FakeAgeSignalGateway(required: { true }, range: { (nil, nil) }),
        ] {
            let state = await resolve(gateway)
            XCTAssertEqual(state, .undetermined)
        }
    }

    /// Outlasts a 50 ms limit and ignores cancellation, like a stuck system
    /// call or a person still reading Apple's sheet.
    private static let stall: @Sendable () async -> Void = {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().asyncAfter(deadline: .now() + 1) { continuation.resume() }
        }
    }

    func test_eligibilityTimeout_isUndetermined_andALateAnswerIsIgnored() async throws {
        let stall = Self.stall
        let gateway = FakeAgeSignalGateway(required: { await stall(); return false })
        let manager = AgeSignalManager(gateway: gateway, timeout: .milliseconds(50))
        let started = ContinuousClock.now
        await manager.resolve()
        XCTAssertEqual(manager.state, .undetermined)
        XCTAssertLessThan(started.duration(to: .now), .seconds(0.9))
        try await Task.sleep(for: .seconds(1.2))
        XCTAssertEqual(manager.state, .undetermined)
        XCTAssertEqual(gateway.requestCount, 0)
    }

    /// Apple's sheet waits on a person, so the request has no time limit.
    func test_slowRangeRequest_isWaitedFor() async {
        let stall = Self.stall
        let gateway = FakeAgeSignalGateway(required: { true }, range: { await stall(); return (18, nil) })
        let state = await resolve(gateway, timeout: .milliseconds(50))
        XCTAssertEqual(state, .resolved(.adult))
    }

    // MARK: - Which iOS can answer what

    func test_rule_ios260_cannotSay() async {
        await assertThrows { try await AgeSignalRule.isRequired(eligible: nil, rangeRequired: nil) }
    }

    func test_rule_ios262_goesByEligibility() async throws {
        let yes = try await AgeSignalRule.isRequired(eligible: { true }, rangeRequired: nil)
        XCTAssertTrue(yes)
        let no = try await AgeSignalRule.isRequired(eligible: { false }, rangeRequired: nil)
        XCTAssertFalse(no)
        await assertThrows { try await AgeSignalRule.isRequired(eligible: { throw Failure() }, rangeRequired: nil) }
    }

    func test_rule_ios264_asksOnlyWhenTheRangeItselfIsRequired() async throws {
        let required = try await AgeSignalRule.isRequired(eligible: { true }, rangeRequired: { true })
        XCTAssertTrue(required)
        let eligibleOnly = try await AgeSignalRule.isRequired(eligible: { true }, rangeRequired: { false })
        XCTAssertFalse(eligibleOnly, "Eligible but the range isn't required: never ask")
        let notEligible = try await AgeSignalRule.isRequired(eligible: { false }, rangeRequired: { throw Failure() })
        XCTAssertFalse(notEligible, "The features aren't read where no law applies")
        await assertThrows { try await AgeSignalRule.isRequired(eligible: { true }, rangeRequired: { throw Failure() }) }
    }

    /// Never "not required": an error or a stall reading the features is unknown.
    func test_rule_errorOrTimeoutReadingFeatures_isUndetermined() async {
        let stall = Self.stall
        let features: [AgeSignalRule.Check] = [{ throw Failure() }, { await stall(); return false }]
        for rangeRequired in features {
            let gateway = FakeAgeSignalGateway(required: {
                try await AgeSignalRule.isRequired(eligible: { true }, rangeRequired: rangeRequired)
            })
            let state = await resolve(gateway, timeout: .milliseconds(50))
            XCTAssertEqual(state, .undetermined)
            XCTAssertEqual(gateway.requestCount, 0)
        }
    }

    private func assertThrows(
        _ check: () async throws -> Bool, file: StaticString = #filePath, line: UInt = #line
    ) async {
        do {
            let answer = try await check()
            XCTFail("Answered \(answer)", file: file, line: line)
        } catch {}
    }

    // MARK: - Inactive scene

    /// A system alert or Control Center can cover the app as the eligibility
    /// answer returns. The request waits for the scene, in the same launch.
    func test_inactiveScene_holdsTheRequestUntilActiveAgain() async throws {
        defer { AnalyticsService.resetForTesting() }
        let spy = SpyAnalyticsClient()
        AnalyticsService.configureForTesting(client: spy, storedEnabled: { true }, allowed: nil)
        let gateway = FakeAgeSignalGateway(required: { true }, range: { (18, nil) })
        let manager = AgeSignalManager(gateway: gateway)

        let launch = manager.start()
        manager.sceneDidResignActive()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(gateway.requestCount, 0, "No request without an active scene")
        XCTAssertEqual(manager.state, .pending)
        XCTAssertEqual(spy.initializeCount, 0, "Analytics still wait")

        XCTAssertNil(manager.start(), "The same launch carries on")
        await launch?.value
        XCTAssertEqual(gateway.requestCount, 1)
        XCTAssertEqual(manager.state, .resolved(.adult))
        XCTAssertEqual(spy.signals, ["app.launched"])
    }

    // MARK: - Analytics

    func test_start_letsAnalyticsRunOnlyWhenAllowed_oncePerLaunch() async {
        let launches: [(FakeAgeSignalGateway, [String])] = [
            (FakeAgeSignalGateway(), ["app.launched"]),
            (FakeAgeSignalGateway(required: { true }, range: { (18, nil) }), ["app.launched"]),
            (FakeAgeSignalGateway(required: { true }, range: { (16, 17) }), []),
            (FakeAgeSignalGateway(required: { true }, range: { nil }), []),
        ]
        defer { AnalyticsService.resetForTesting() }
        for (gateway, signals) in launches {
            let spy = SpyAnalyticsClient()
            AnalyticsService.configureForTesting(client: spy, storedEnabled: { true }, allowed: nil)
            let manager = AgeSignalManager(gateway: gateway)
            let launch = manager.start()
            XCTAssertNil(manager.start(), "Only the first activation counts")
            XCTAssertEqual(spy.initializeCount, 0, "Nothing starts before the answer")
            await launch?.value
            XCTAssertEqual(spy.signals, signals, "\(manager.state)")
            XCTAssertEqual(spy.initializeCount, signals.count)
            XCTAssertEqual(spy.parameters, signals.map { _ in [:] })
        }
    }

    // MARK: - Nothing stored

    func test_resolvingAMinor_writesToNoStore() async throws {
        let shared = try XCTUnwrap(UserDefaults(suiteName: AppGroup.identifier))
        let before = (UserDefaults.standard.dictionaryRepresentation(), shared.dictionaryRepresentation())

        let state = await resolve(FakeAgeSignalGateway(required: { true }, range: { (13, 15) }))
        XCTAssertEqual(state, .resolved(.from13To15))

        XCTAssertEqual(UserDefaults.standard.dictionaryRepresentation() as NSDictionary, before.0 as NSDictionary)
        XCTAssertEqual(shared.dictionaryRepresentation() as NSDictionary, before.1 as NSDictionary)
        XCTAssertFalse(CoreDataStack.shared.viewContext.hasChanges)
    }
}
