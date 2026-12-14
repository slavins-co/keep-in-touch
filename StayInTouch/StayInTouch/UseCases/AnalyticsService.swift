//
//  AnalyticsService.swift
//  KeepInTouch
//

import Foundation
import TelemetryDeck

/// Thin seam over the TelemetryDeck SDK so opt-out behavior is unit-testable.
protocol AnalyticsClient: Sendable {
    /// Minimum time the SDK must run after `initialize` before `terminate` is safe.
    var minimumRunTimeBeforeTerminate: TimeInterval { get }
    func initialize(appID: String)
    func terminate()
    func signal(_ name: String, parameters: [String: String])
}

extension AnalyticsClient {
    var minimumRunTimeBeforeTerminate: TimeInterval { 0 }
}

struct TelemetryDeckClient: AnalyticsClient {
    /// TelemetryDeck 2.x schedules `generateNewSession()` ~0.5 s after
    /// `initialize`. If `terminate` runs first, that call reaches
    /// `TelemetryManager.shared` with no manager: `assertionFailure` in Debug,
    /// and in Release an unregistered fallback manager that loads the signal
    /// cache, sends, and re-schedules itself. Terminate only after that window.
    var minimumRunTimeBeforeTerminate: TimeInterval { 1.0 }

    func initialize(appID: String) {
        TelemetryDeck.initialize(config: TelemetryDeck.Config(appID: appID))
    }

    func terminate() {
        TelemetryDeck.terminate()
    }

    func signal(_ name: String, parameters: [String: String]) {
        TelemetryDeck.signal(name, parameters: parameters)
    }
}

enum AnalyticsService {
    private static let appID = "C41D550D-50EA-40BC-9605-584654EE2D5B"
    private static let lock = NSLock()
    // Guarded by `lock` on every access, so concurrent access is serialized.
    // `nonisolated(unsafe)` documents that the synchronization is manual
    // rather than actor-provided.
    nonisolated(unsafe) private static var client: AnalyticsClient = TelemetryDeckClient()
    nonisolated(unsafe) private static var storedEnabled: () -> Bool = {
        AppDependencies.shared.settingsRepository.fetch()?.analyticsEnabled ?? true
    }
    nonisolated(unsafe) private static var _isInitialized = false
    nonisolated(unsafe) private static var _isEnabled = true
    /// True only while the SDK is running. When analytics is off, the SDK is
    /// never started, so no signal (not even a session-start) leaves the device.
    nonisolated(unsafe) private static var _sdkRunning = false
    nonisolated(unsafe) private static var _sdkStartedAt = Date.distantPast

    /// Reads the stored setting first; starts the SDK only when analytics is on.
    static func initialize() {
        lock.withLock {
            guard !_isInitialized else { return }
            _isEnabled = storedEnabled()
            _isInitialized = true
            startSDKIfNeeded()
        }
    }

    static func track(_ signal: String, parameters: [String: String] = [:]) {
        initialize()
        // Signal under the lock so a concurrent toggle-off can't terminate the
        // SDK between the enabled check and the send.
        lock.withLock {
            guard _isEnabled, _sdkRunning else { return }
            client.signal(signal, parameters: parameters)
        }
    }

    /// Toggle-off stops the SDK entirely; toggle-on starts it if needed.
    static func updateEnabled(_ enabled: Bool) {
        lock.withLock {
            _isEnabled = enabled
            if enabled {
                startSDKIfNeeded()
            } else {
                stopSDKIfNeeded()
            }
        }
    }

    // MARK: - Test support

    static func configureForTesting(client: AnalyticsClient, storedEnabled: @escaping () -> Bool) {
        lock.withLock {
            self.client = client
            self.storedEnabled = storedEnabled
            _isInitialized = false
            _isEnabled = true
            _sdkRunning = false
            _sdkStartedAt = .distantPast
        }
    }

    static func resetForTesting() {
        lock.withLock {
            client = TelemetryDeckClient()
            storedEnabled = {
                AppDependencies.shared.settingsRepository.fetch()?.analyticsEnabled ?? true
            }
            _isInitialized = false
            _isEnabled = true
            _sdkRunning = false
            _sdkStartedAt = .distantPast
        }
    }

    // MARK: - Private

    // Caller must hold `lock`.
    private static func startSDKIfNeeded() {
        guard _isEnabled, !_sdkRunning else { return }
        client.initialize(appID: appID)
        _sdkRunning = true
        _sdkStartedAt = Date()
    }

    // Caller must hold `lock`. While a deferred stop is pending, `_isEnabled`
    // is already false, so `track` sends nothing.
    private static func stopSDKIfNeeded() {
        guard !_isEnabled, _sdkRunning else { return }
        let remaining = client.minimumRunTimeBeforeTerminate - Date().timeIntervalSince(_sdkStartedAt)
        guard remaining <= 0 else {
            DispatchQueue.main.asyncAfter(deadline: .now() + remaining) {
                lock.withLock { stopSDKIfNeeded() }
            }
            return
        }
        client.terminate()
        _sdkRunning = false
    }
}
