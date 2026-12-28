//
//  MockUserNotificationCenter.swift
//  KeepInTouchTests
//

import UserNotifications
@testable import StayInTouch

final class MockUserNotificationCenter: UserNotificationCenterProtocol, @unchecked Sendable {
    enum Operation {
        case removeAll
        case add(UNNotificationRequest)
        case setBadge(Int)
        case setCategories
    }

    // E6 added concurrent `notificationCenter.add` calls via TaskGroup
    // inside the scheduler. Real `UNUserNotificationCenter` is documented
    // thread-safe; this mock must be too. Guard all mutable state behind
    // a lock so parallel `add(_:)` calls cannot race on `Array.append`.
    private let lock = NSLock()
    private var _addedRequests: [UNNotificationRequest] = []
    private var _categoriesSet: Set<UNNotificationCategory> = []
    private var _badgeCounts: [Int] = []
    private var _removeAllCallCount = 0
    private var _removeAllDeliveredCallCount = 0
    private var _operations: [Operation] = []
    private var _authorizationStatus: UNAuthorizationStatus = .authorized
    private var _grantOnRequest = true
    private var _requestCount = 0

    /// Status the mock reports. Defaults to `.authorized` so scheduler tests
    /// that predate the authorization gate keep working.
    var status: UNAuthorizationStatus {
        get { lock.withLock { _authorizationStatus } }
        set { lock.withLock { _authorizationStatus = newValue } }
    }
    /// What the system prompt answers when status is `.notDetermined`.
    var grantOnRequest: Bool {
        get { lock.withLock { _grantOnRequest } }
        set { lock.withLock { _grantOnRequest = newValue } }
    }
    var requestAuthorizationCallCount: Int {
        lock.withLock { _requestCount }
    }

    var addedRequests: [UNNotificationRequest] {
        get { lock.lock(); defer { lock.unlock() }; return _addedRequests }
        set { lock.lock(); defer { lock.unlock() }; _addedRequests = newValue }
    }
    var categoriesSet: Set<UNNotificationCategory> {
        get { lock.lock(); defer { lock.unlock() }; return _categoriesSet }
    }
    var badgeCounts: [Int] {
        get { lock.lock(); defer { lock.unlock() }; return _badgeCounts }
    }
    var removeAllCallCount: Int {
        get { lock.lock(); defer { lock.unlock() }; return _removeAllCallCount }
    }
    var removeAllDeliveredCallCount: Int {
        lock.withLock { _removeAllDeliveredCallCount }
    }
    var operations: [Operation] {
        get { lock.lock(); defer { lock.unlock() }; return _operations }
    }

    func setNotificationCategories(_ categories: Set<UNNotificationCategory>) {
        lock.lock(); defer { lock.unlock() }
        _categoriesSet = categories
        _operations.append(.setCategories)
    }

    func add(_ request: UNNotificationRequest) async throws {
        // Swift 6 forbids NSLock.lock()/unlock() in async contexts (deadlock
        // risk across suspension); use scoped withLock instead.
        lock.withLock {
            _addedRequests.append(request)
            _operations.append(.add(request))
        }
    }

    // The hooks are locked too: the protocol's async requirements are
    // `@concurrent` (#516), so these methods run off the main actor while
    // tests set the hooks from it.
    private var _duringFirstSetBadge: (@MainActor @Sendable () async -> Void)?
    private var _duringRequest: (@MainActor @Sendable () async -> Void)?

    /// Runs once, inside the first `setBadgeCount`, to hold a run part way.
    var duringFirstSetBadge: (@MainActor @Sendable () async -> Void)? {
        get { lock.withLock { _duringFirstSetBadge } }
        set { lock.withLock { _duringFirstSetBadge = newValue } }
    }

    func setBadgeCount(_ newBadgeCount: Int) async throws {
        let hook = lock.withLock {
            defer { _duringFirstSetBadge = nil }
            return _duringFirstSetBadge
        }
        if let hook {
            await hook()
        }
        lock.withLock {
            _badgeCounts.append(newBadgeCount)
            _operations.append(.setBadge(newBadgeCount))
        }
    }

    func removeAllPendingNotificationRequests() {
        lock.lock(); defer { lock.unlock() }
        _removeAllCallCount += 1
        _addedRequests = []
        _operations.append(.removeAll)
    }

    func removeAllDeliveredNotifications() {
        lock.withLock { _removeAllDeliveredCallCount += 1 }
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        lock.withLock { _authorizationStatus }
    }

    /// Runs while the "system prompt" is up.
    var duringRequest: (@MainActor @Sendable () async -> Void)? {
        get { lock.withLock { _duringRequest } }
        set { lock.withLock { _duringRequest = newValue } }
    }

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        if let duringRequest { await duringRequest() }
        return lock.withLock {
            _requestCount += 1
            // Like the real center: the prompt only appears when undetermined.
            if _authorizationStatus == .notDetermined {
                _authorizationStatus = _grantOnRequest ? .authorized : .denied
            }
            return _authorizationStatus == .authorized
        }
    }
}
