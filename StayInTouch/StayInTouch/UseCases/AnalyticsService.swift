//
//  AnalyticsService.swift
//  KeepInTouch
//

import Foundation
import TelemetryDeck

/// Thin seam over the TelemetryDeck SDK so opt-out behavior is unit-testable.
protocol AnalyticsClient: Sendable {
    func initialize(appID: String)
    func terminate()
    func signal(_ name: String, parameters: [String: String])
}

struct TelemetryDeckClient: AnalyticsClient {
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
        let (enabled, client) = lock.withLock { (_isEnabled && _sdkRunning, self.client) }
        guard enabled else { return }
        client.signal(signal, parameters: parameters)
    }

    /// Toggle-off stops the SDK entirely; toggle-on starts it if needed.
    static func updateEnabled(_ enabled: Bool) {
        lock.withLock {
            _isEnabled = enabled
            if enabled {
                startSDKIfNeeded()
            } else if _sdkRunning {
                client.terminate()
                _sdkRunning = false
            }
        }
    }

    // Caller must hold `lock`.
    private static func startSDKIfNeeded() {
        guard _isEnabled, !_sdkRunning else { return }
        client.initialize(appID: appID)
        _sdkRunning = true
    }

    // MARK: - Test support

    static func configureForTesting(client: AnalyticsClient, storedEnabled: @escaping () -> Bool) {
        lock.withLock {
            self.client = client
            self.storedEnabled = storedEnabled
            _isInitialized = false
            _isEnabled = true
            _sdkRunning = false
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
        }
    }
}
