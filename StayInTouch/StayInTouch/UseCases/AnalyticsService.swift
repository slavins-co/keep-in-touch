//
//  AnalyticsService.swift
//  KeepInTouch
//

import CryptoKit
import Foundation
import TelemetryDeck

/// Thin seam over the TelemetryDeck SDK so opt-out behavior is unit-testable.
protocol AnalyticsClient: Sendable {
    /// Minimum time the SDK must run after `initialize` before `terminate` is safe.
    var minimumRunTimeBeforeTerminate: TimeInterval { get }
    func initialize(appID: String)
    func terminate()
    func signal(_ name: String, parameters: [String: String])
    /// Deletes what earlier launches left on disk: unsent signals and usage history.
    func discardStoredData()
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

    /// TelemetryDeck 2.x saves unsent signals here in the background (its
    /// `SignalCache.fileURL()`) and sends them the next time it starts. It has no
    /// call to clear them, so check the name when updating the SDK.
    static let unsentSignalsURL = URL.cachesDirectory.appending(path: "telemetrysignalcache")

    /// TelemetryDeck 2.x keeps its usage history here (`TelemetryDeck.customDefaults`):
    /// first day, days used, sessions. It adds them to every signal, so left in
    /// place a later yes would send them. Check this name too when updating the SDK.
    static let historySuiteName: String = {
        let hash = SHA256.hash(data: Data(AnalyticsService.appID.utf8))
        return "com.telemetrydeck." + hash.map { String(format: "%02x", $0) }.joined().suffix(12)
    }()

    func discardStoredData() {
        try? FileManager.default.removeItem(at: Self.unsentSignalsURL)
        UserDefaults.standard.removePersistentDomain(forName: Self.historySuiteName)
    }
}

enum AnalyticsService {
    fileprivate static let appID = "C41D550D-50EA-40BC-9605-584654EE2D5B"
    private static let lock = NSLock()
    // Guarded by `lock` on every access, so concurrent access is serialized.
    // `nonisolated(unsafe)` documents that the synchronization is manual
    // rather than actor-provided.
    nonisolated(unsafe) private static var client: AnalyticsClient = TelemetryDeckClient()
    /// Nil when the settings can't be read.
    nonisolated(unsafe) private static var storedEnabled: () -> Bool? = {
        AppDependencies.shared.settingsRepository.fetch().map(hasConsent)
    }
    /// UI-test launches (`-uiTesting`) never start the SDK or send (#478).
    nonisolated(unsafe) private static var isSuppressed =
        ProcessInfo.processInfo.arguments.contains(CoreDataStack.uiTestingArgument)
    nonisolated(unsafe) private static var _isInitialized = false
    nonisolated(unsafe) private static var _isEnabled = true
    /// The settings couldn't be read at launch, so what the SDK left on disk may
    /// predate any yes.
    nonisolated(unsafe) private static var _discardsBeforeStart = false
    /// Whether the age signal lets analytics run (#554). Nil until it is known:
    /// signals wait in `_waiting`, in memory only, and the SDK stays off.
    nonisolated(unsafe) private static var _isAllowed: Bool?
    nonisolated(unsafe) private static var _waiting: [(name: String, parameters: [String: String])] = []
    private static let maxWaiting = 50
    /// True only while the SDK is running. When analytics is off, the SDK is
    /// never started, so no signal (not even a session-start) leaves the device.
    nonisolated(unsafe) private static var _sdkRunning = false
    /// When the SDK last started, on a monotonic clock (a wall-clock jump must not
    /// shorten the terminate window). `ContinuousClock` is not a required-reason
    /// API, unlike `ProcessInfo.systemUptime`.
    nonisolated(unsafe) private static var _sdkStartedAt: ContinuousClock.Instant?

    /// Off until the person said yes (#570). A setting left on from before the
    /// app asked is not a yes.
    static func hasConsent(_ settings: AppSettings?) -> Bool {
        guard let settings else { return false }
        return settings.analyticsEnabled && settings.analyticsAnswered
    }

    /// Reads the stored setting first; starts the SDK only when analytics is on
    /// and allowed. When it is off, what the SDK left on disk goes too: a version
    /// that never asked may have saved it, and a later yes must not send it (#570).
    /// Settings that can't be read count as off, but may hold a yes, so that data
    /// is kept until a yes is given again.
    static func initialize() {
        lock.withLock {
            guard !_isInitialized else { return }
            let stored = storedEnabled()
            _isEnabled = stored ?? false
            _isInitialized = true
            if stored == false, !isSuppressed { client.discardStoredData() }
            _discardsBeforeStart = stored == nil
            startSDKIfNeeded()
        }
    }

    static func track(_ signal: String, parameters: [String: String] = [:]) {
        initialize()
        // Signal under the lock so a concurrent toggle-off can't terminate the
        // SDK between the enabled check and the send.
        lock.withLock {
            if _isAllowed == nil, _isEnabled, !isSuppressed {
                _waiting = _waiting.suffix(maxWaiting - 1) + [(signal, parameters)]
            }
            guard _isAllowed == true, _isEnabled, _sdkRunning else { return }
            client.signal(signal, parameters: parameters)
        }
    }

    /// The age signal's verdict for this launch: send what waited, or drop it.
    static func setAllowed(_ allowed: Bool) {
        initialize()
        lock.withLock {
            _isAllowed = allowed
            startSDKIfNeeded()
            if _sdkRunning { _waiting.forEach { client.signal($0.name, parameters: $0.parameters) } }
            _waiting = []
        }
    }

    /// Toggle-off stops the SDK entirely; toggle-on starts it if needed.
    static func updateEnabled(_ enabled: Bool) {
        lock.withLock {
            _isEnabled = enabled
            if enabled {
                if _discardsBeforeStart, !isSuppressed { client.discardStoredData() }
                _discardsBeforeStart = false
                startSDKIfNeeded()
            } else {
                _waiting = []
                stopSDKIfNeeded()
            }
        }
    }

    // MARK: - Test support

    static func configureForTesting(
        client: AnalyticsClient,
        storedEnabled: @escaping () -> Bool?,
        allowed: Bool?,
        launchArguments: [String] = []
    ) {
        lock.withLock {
            self.client = client
            self.storedEnabled = storedEnabled
            isSuppressed = launchArguments.contains(CoreDataStack.uiTestingArgument)
            _isAllowed = allowed
            _waiting = []
            _isInitialized = false
            _discardsBeforeStart = false
            _isEnabled = true
            _sdkRunning = false
            _sdkStartedAt = nil
        }
    }

    static func resetForTesting() {
        lock.withLock {
            client = TelemetryDeckClient()
            isSuppressed = ProcessInfo.processInfo.arguments.contains(CoreDataStack.uiTestingArgument)
            _isAllowed = nil
            _waiting = []
            storedEnabled = {
                AppDependencies.shared.settingsRepository.fetch().map(hasConsent)
            }
            _isInitialized = false
            _discardsBeforeStart = false
            _isEnabled = true
            _sdkRunning = false
            _sdkStartedAt = nil
        }
    }

    // MARK: - Private

    // Caller must hold `lock`.
    private static func startSDKIfNeeded() {
        guard _isAllowed == true, _isEnabled, !isSuppressed, !_sdkRunning else { return }
        client.initialize(appID: appID)
        _sdkRunning = true
        _sdkStartedAt = ContinuousClock.now
    }

    // Caller must hold `lock`. While a deferred stop is pending, `_isEnabled`
    // is already false, so `track` sends nothing.
    private static func stopSDKIfNeeded() {
        guard !_isEnabled, _sdkRunning else { return }
        let elapsed = _sdkStartedAt.map { $0.duration(to: ContinuousClock.now) } ?? .seconds(Int.max)
        let elapsedSeconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        let remaining = client.minimumRunTimeBeforeTerminate - elapsedSeconds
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
