//
//  PreviewFixtures.swift
//  KeepInTouch
//
//  Shared fixtures for every design-audit preview. In-memory Core Data store
//  seeded with Apple's simulator sample contacts, plus "Mom" and one long
//  fixture name. Real production views read from it, so no view is mocked.
//
//  Public surface: PreviewSpec, PreviewStatus, PreviewPerson, PreviewTouch,
//  PreviewFixtures, PreviewStore, PreviewStoreKitGateway, PreviewContext,
//  PreviewHost, PreviewHomeScreen, View.previewBoldText().
//

#if DEBUG
import Combine
import Contacts
import CoreData
import SwiftUI

// MARK: - Spec

struct PreviewSpec {
    let name: String
    var nickname: String? = nil
    let cadence: String          // default cadence name: Weekly, Bi-Weekly, Monthly, Quarterly
    let daysSince: Int?          // nil = never logged
    var method: TouchMethod? = nil
    var groups: [String] = []
    var birthdayToday = false
    var paused = false
    var snoozedForDays: Int? = nil
    var contactUnavailable = false
    var note: String? = nil
    var avatarHex: String = "#AA96DA"
}

enum PreviewStatus { case overdue, dueToday, dueSoon, onTrack, paused }

/// Display model derived from a spec with the default cadences
/// (Weekly 7/2, Bi-Weekly 14/3, Monthly 30/5, Quarterly 90/10).
struct PreviewPerson: Identifiable {
    let id = UUID()
    let spec: PreviewSpec

    var name: String { spec.name }
    var nickname: String? { spec.nickname }
    var initials: String { InitialsBuilder.initials(for: spec.name) }
    var cadenceDays: Int { ["Weekly": 7, "Bi-Weekly": 14, "Monthly": 30, "Quarterly": 90][spec.cadence] ?? 30 }
    var warningDays: Int { ["Weekly": 2, "Bi-Weekly": 3, "Monthly": 5, "Quarterly": 10][spec.cadence] ?? 5 }
    var dueIn: Int? { spec.daysSince.map { cadenceDays - $0 } }
    var status: PreviewStatus {
        if spec.paused { return .paused }
        guard let due = dueIn else { return .overdue }
        if due < 0 { return .overdue }
        if due == 0 { return .dueToday }
        if due <= warningDays { return .dueSoon }
        return .onTrack
    }
}

struct PreviewTouch: Identifiable {
    let id = UUID()
    let method: TouchMethod
    let daysAgo: Int
    var timeOfDay: String? = nil
    var note: String? = nil
}

// MARK: - Fixture data

enum PreviewFixtures {
    /// Fixed "today" for plain-struct renders: Monday 14 Dec 2026.
    static var today: Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 9)) ?? Date()
    }

    static let longName = "Maximiliana Longname-Fixture"

    /// A worst-case note: long, with line breaks and an unbroken URL-like token.
    static let longNote = """
        Ask how the new job is going. She mentioned a trip in March and a possible move across the country, \
        so check whether the lease is sorted. Bring up the photo book from the reunion and the recipe she \
        promised. Remember the dog is called Biscuit and is recovering from surgery.
        https://example.com/a/very/long/unbroken/link/that/never/wraps/nicely/anywhere/at-all
        """

    /// The original eight (same people as the design-lab fixtures).
    static var baseSpecs: [PreviewSpec] {
        [
            PreviewSpec(name: "Kate Bell", cadence: "Bi-Weekly", daysSince: 23, method: .text, groups: ["Friend"],
                        note: longNote, avatarHex: "#AA96DA"),
            PreviewSpec(name: longName, nickname: "Max", cadence: "Monthly", daysSince: 41, method: .call,
                        groups: ["Work", "Mentor"], avatarHex: "#4ECDC4"),
            PreviewSpec(name: "Mom", cadence: "Weekly", daysSince: 8, method: .call, groups: ["Family"], avatarHex: "#FF6B6B"),
            PreviewSpec(name: "Anna Haro", cadence: "Bi-Weekly", daysSince: 12, method: .text, groups: ["Friend"],
                        birthdayToday: true, avatarHex: "#FFD93D"),
            PreviewSpec(name: "Daniel Higgins Jr.", cadence: "Monthly", daysSince: 27, method: .irl, avatarHex: "#6BCB77"),
            PreviewSpec(name: "John Appleseed", cadence: "Quarterly", daysSince: 15, method: .email, groups: ["Work"], avatarHex: "#95E1D3"),
            PreviewSpec(name: "Hank M. Zakroff", cadence: "Monthly", daysSince: 4, method: .facetime, groups: ["Friend"], avatarHex: "#F38181"),
            PreviewSpec(name: "David Taylor", cadence: "Bi-Weekly", daysSince: 30, method: .text, paused: true, avatarHex: "#FCBAD3"),
        ]
    }

    /// Fills the status gaps: due today, never logged, snoozed, unavailable.
    static var extraStatusSpecs: [PreviewSpec] {
        [
            PreviewSpec(name: "Fixture Due Today", cadence: "Monthly", daysSince: 30, method: .text, avatarHex: "#A0C4FF"),
            PreviewSpec(name: "Fixture Never Logged", cadence: "Monthly", daysSince: nil, avatarHex: "#BDB2FF"),
            PreviewSpec(name: "Fixture Snoozed", cadence: "Weekly", daysSince: 20, method: .call, snoozedForDays: 5, avatarHex: "#FFC6FF"),
            PreviewSpec(name: "Fixture Unavailable", cadence: "Quarterly", daysSince: 60, method: .email,
                        contactUnavailable: true, avatarHex: "#CAFFBF"),
        ]
    }

    /// Eight base people plus the status gap fillers: every Home bucket and row state.
    static var allSpecs: [PreviewSpec] { baseSpecs + extraStatusSpecs }

    /// `count` generated people for scroll states. Names are obviously fake.
    static func specs(count: Int) -> [PreviewSpec] {
        let cadences = ["Weekly", "Bi-Weekly", "Monthly", "Quarterly"]
        let methods: [TouchMethod] = [.text, .call, .irl, .email, .facetime]
        let colors = ["#AA96DA", "#4ECDC4", "#FF6B6B", "#FFD93D", "#6BCB77", "#95E1D3", "#F38181", "#FCBAD3"]
        return (0..<count).map { i in
            PreviewSpec(
                name: "Fixture Person \(String(format: "%03d", i + 1))",
                cadence: cadences[i % cadences.count],
                daysSince: i % 9 == 0 ? nil : (i * 7) % 100,
                method: methods[i % methods.count],
                groups: i % 3 == 0 ? ["Friend"] : [],
                avatarHex: colors[i % colors.count]
            )
        }
    }

    /// 100 people for scroll states.
    static var hundredSpecs: [PreviewSpec] { specs(count: 100) }

    /// One short of the free cap, so adding one more hits the paywall gate.
    static var nearCapSpecs: [PreviewSpec] { specs(count: max(0, ProConfig.freeContactLimit - 1)) }

    static var people: [PreviewPerson] { allSpecs.map(PreviewPerson.init(spec:)) }
    static var kate: PreviewPerson { PreviewPerson(spec: baseSpecs[0]) }

    static var kateHistory: [PreviewTouch] {
        [
            PreviewTouch(method: .text, daysAgo: 23, timeOfDay: "Evening", note: "Sent the photos from the reunion"),
            PreviewTouch(method: .call, daysAgo: 41, note: "Caught up on her move"),
            PreviewTouch(method: .irl, daysAgo: 70, note: "Coffee at the usual place"),
            PreviewTouch(method: .text, daysAgo: 98),
            PreviewTouch(method: .call, daysAgo: 131, note: "Birthday call"),
        ]
    }

    /// Onboarding model with contacts access in the given state (default denied).
    /// Settings reads `ContactsFetcher` directly, so it cannot be forced denied
    /// without a production change; onboarding can.
    @MainActor
    static func onboardingViewModel(
        contacts: CNAuthorizationStatus = .denied,
        stack: CoreDataStack? = nil
    ) -> OnboardingViewModel {
        let store = stack ?? PreviewStore.make(specs: [], onboardingCompleted: false)
        return OnboardingViewModel(
            coreDataStack: store,
            contactsAuthorizationStatus: { contacts },
            requestContactsAccess: { false },
            fetchContacts: { [] },
            announce: { _ in }
        )
    }
}

// MARK: - Store

@MainActor
enum PreviewStore {
    /// In-memory store with the default cadences and groups, seeded with `specs`
    /// (dates relative to now, so the real calculator agrees).
    static func make(
        specs: [PreviewSpec] = PreviewFixtures.allSpecs,
        demoMode: Bool = false,
        grandfathered: Bool = false,
        onboardingCompleted: Bool = true,
        configure: (inout AppSettings) -> Void = { _ in }
    ) -> CoreDataStack {
        let stack = CoreDataStack.make(inMemory: true, shouldSeedDefaults: true)
        let deps = AppDependencies(context: stack.viewContext)
        let cadences = deps.cadenceRepository.fetchAll()
        let groups = deps.groupRepository.fetchAll()
        let now = Date()
        let calendar = Calendar.current
        let today = calendar.dateComponents([.month, .day], from: now)

        if var settings = deps.settingsRepository.fetch() {
            settings.demoModeEnabled = demoMode
            settings.isGrandfathered = grandfathered
            settings.proStatusEvaluated = true
            settings.onboardingCompleted = onboardingCompleted
            configure(&settings)
            try? deps.settingsRepository.save(settings)
        }

        for (index, spec) in specs.enumerated() {
            guard let cadence = cadences.first(where: { $0.name == spec.cadence }) else { continue }
            let last = spec.daysSince.flatMap { calendar.date(byAdding: .day, value: -$0, to: now) }
            let snooze = spec.snoozedForDays.flatMap { calendar.date(byAdding: .day, value: $0, to: now) }
            let person = Person(
                identity: Person.Identity(
                    id: UUID(),
                    displayName: spec.name,
                    nickname: spec.nickname,
                    initials: InitialsBuilder.initials(for: spec.name),
                    avatarColor: spec.avatarHex
                ),
                cadenceId: cadence.id,
                groupIds: groups.filter { spec.groups.contains($0.name) }.map(\.id),
                isPaused: spec.paused,
                isTracked: true,
                birthday: spec.birthdayToday ? Birthday(month: today.month ?? 1, day: today.day ?? 1, year: nil) : nil,
                touchState: Person.TouchState(
                    lastTouchAt: last,
                    lastTouchMethod: spec.method,
                    nextTouchNotes: spec.note,
                    snoozedUntil: snooze,
                    cadenceAddedAt: calendar.date(byAdding: .day, value: -200, to: now)
                ),
                notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
                metadata: Person.Metadata(
                    contactUnavailable: spec.contactUnavailable,
                    isDemoData: demoMode,
                    createdAt: now,
                    modifiedAt: now,
                    sortOrder: index
                )
            )
            try? deps.personRepository.save(person)
            // One event per logged spec, matching the headline fields, so
            // store-backed screens show a postmark and a ledger (#454).
            if let last, let method = spec.method {
                try? deps.touchEventRepository.save(TouchEvent(
                    id: UUID(), personId: person.id, at: last, method: method, notes: nil,
                    timeOfDay: nil, createdAt: last, modifiedAt: last
                ))
            }
        }
        return stack
    }

    /// Kate Bell as a domain person, plus detail-screen preview data.
    static func kateDetail(note: String? = PreviewFixtures.longNote) -> (Person, PersonDetailViewModel.PreviewData) {
        let now = Date()
        let calendar = Calendar.current
        let cadence = Cadence(id: UUID(), name: "Bi-Weekly", frequencyDays: 14, warningDays: 3, colorHex: nil,
                              isDefault: true, sortOrder: 1, createdAt: now, modifiedAt: now)
        let friend = Group(id: UUID(), name: "Friend", colorHex: "#34C759", sortOrder: 2, createdAt: now, modifiedAt: now)
        let spec = PreviewFixtures.baseSpecs[0]
        let personId = UUID()
        let events: [TouchEvent] = PreviewFixtures.kateHistory.map { touch in
            let at = calendar.date(byAdding: .day, value: -touch.daysAgo, to: now) ?? now
            return TouchEvent(id: UUID(), personId: personId, at: at, method: touch.method, notes: touch.note,
                              timeOfDay: touch.timeOfDay.flatMap(TimeOfDay.init(rawValue:)), createdAt: at, modifiedAt: at)
        }
        let person = Person(
            identity: Person.Identity(id: personId, displayName: spec.name, initials: "KB", avatarColor: spec.avatarHex),
            cadenceId: cadence.id,
            groupIds: [friend.id],
            isPaused: false,
            isTracked: true,
            birthday: Birthday(month: 1, day: 20, year: nil),
            touchState: Person.TouchState(
                lastTouchAt: events.first?.at,
                lastTouchMethod: .text,
                lastTouchNotes: events.first?.notes,
                nextTouchNotes: note,
                cadenceAddedAt: calendar.date(byAdding: .day, value: -200, to: now)
            ),
            notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
            metadata: Person.Metadata(contactUnavailable: false, isDemoData: false, createdAt: now, modifiedAt: now, sortOrder: 0)
        )
        let data = PersonDetailViewModel.PreviewData(
            cadence: cadence, cadences: [cadence], groups: [friend], touchEvents: events,
            phone: "(555) 564-8583", email: "kate-bell@mac.com", contactBirthday: nil
        )
        return (person, data)
    }
}

// MARK: - Purchases

/// StoreKit stand-in. `.loaded` shows a price, `.failed` the Try Again state,
/// `.hang` stays on the spinner.
struct PreviewStoreKitGateway: StoreKitGateway {
    enum Mode: Sendable { case loaded, failed, hang }
    var mode: Mode = .loaded
    var ownsPro = false

    func loadProducts(ids: [String]) async throws -> [ProProduct] {
        switch mode {
        case .loaded: return [ProProduct(id: ProConfig.proProductID, displayName: "Keep In Touch Pro", displayPrice: "$9.99")]
        case .failed: throw CancellationError()
        case .hang:
            try await Task.sleep(for: .seconds(3600))
            return []
        }
    }
    func ownedProductIDs() async -> Set<String> { ownsPro ? [ProConfig.proProductID] : [] }
    func purchase(productID: String) async throws -> PurchaseOutcome { .cancelled }
    func sync() async throws {}
    func transactionUpdates() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}

extension PurchaseManager {
    /// Free user: not grandfathered, no purchase.
    static func previewFree(
        store: CoreDataStack,
        gateway: PreviewStoreKitGateway = PreviewStoreKitGateway()
    ) -> PurchaseManager {
        make(store: store, gateway: gateway, pro: false)
    }

    /// Pro user (beta override seeds `isPro` true synchronously).
    static func previewPro(
        store: CoreDataStack,
        gateway: PreviewStoreKitGateway = PreviewStoreKitGateway(ownsPro: true)
    ) -> PurchaseManager {
        make(store: store, gateway: gateway, pro: true)
    }

    private static func make(store: CoreDataStack, gateway: PreviewStoreKitGateway, pro: Bool) -> PurchaseManager {
        PurchaseManager(
            gateway: gateway,
            settingsRepository: CoreDataAppSettingsRepository(context: store.viewContext),
            writeCache: { _ in },
            reloadWidgets: {},
            grantsProForTesting: pro
        )
    }
}

// MARK: - Host

/// Everything a real view tree needs: store, dependencies, purchases.
@MainActor
final class PreviewContext: ObservableObject {
    let stack: CoreDataStack
    let dependencies: AppDependencies
    let purchases: PurchaseManager

    init(specs: [PreviewSpec], pro: Bool, demoMode: Bool, gateway: PreviewStoreKitGateway?) {
        let stack = PreviewStore.make(specs: specs, demoMode: demoMode, grandfathered: false)
        self.stack = stack
        self.dependencies = AppDependencies(context: stack.viewContext)
        self.purchases = pro
            ? .previewPro(store: stack, gateway: gateway ?? PreviewStoreKitGateway(ownsPro: true))
            : .previewFree(store: stack, gateway: gateway ?? PreviewStoreKitGateway())
    }
}

/// Builds a seeded in-memory store once and injects managedObjectContext,
/// dependencies and PurchaseManager before handing the context to `content`.
/// Add further `@EnvironmentObject`s inside `content`.
struct PreviewHost<Content: View>: View {
    @StateObject private var context: PreviewContext
    private let content: (PreviewContext) -> Content

    init(
        specs: [PreviewSpec] = PreviewFixtures.allSpecs,
        pro: Bool = false,
        demoMode: Bool = false,
        gateway: PreviewStoreKitGateway? = nil,
        @ViewBuilder content: @escaping (PreviewContext) -> Content
    ) {
        _context = StateObject(wrappedValue: PreviewContext(specs: specs, pro: pro, demoMode: demoMode, gateway: gateway))
        self.content = content
    }

    var body: some View {
        content(context)
            .environment(\.managedObjectContext, context.stack.viewContext)
            .environment(\.dependencies, context.dependencies)
            .environmentObject(context.purchases)
    }
}

/// The real HomeView on the host's store, inside a tab bar like the app.
struct PreviewHomeScreen: View {
    @StateObject private var viewModel: HomeViewModel
    @StateObject private var selection = SelectionCoordinator()

    init(context: PreviewContext) {
        _viewModel = StateObject(wrappedValue: HomeViewModel(dependencies: context.dependencies))
    }

    var body: some View {
        TabView {
            HomeView(viewModel: viewModel, selectionCoordinator: selection, recentGroups: [], selectPerson: { _ in })
                .tabItem { Label("Home", systemImage: "house") }
            Text("Contacts").tabItem { Label("Contacts", systemImage: "person.2") }
            Text("Settings").tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .tint(DS.Colors.accent)
    }
}

// MARK: - Bold Text

struct PreviewBoldText: ViewModifier {
    func body(content: Content) -> some View {
        content.environment(\.legibilityWeight, .bold)
    }
}

extension View {
    /// Simulates Settings > Accessibility > Bold Text.
    func previewBoldText() -> some View { modifier(PreviewBoldText()) }
}

// MARK: - Shared-store seeding

extension PreviewStore {
    @MainActor private static var sharedSignature = ""

    /// Several Settings screens build their view models from
    /// `AppDependencies.shared` (no injection seam). This replaces the people
    /// in that store with `specs` so those screens show fixture data. Runs
    /// once per distinct `key`; later calls with the same key are no-ops.
    @MainActor
    static func reseedShared(
        specs: [PreviewSpec],
        demoMode: Bool = false,
        key: String,
        configure: (inout AppSettings) -> Void = { _ in }
    ) {
        // Deletes every person in the shared store: only ever inside an Xcode preview.
        guard ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" else { return }
        let signature = "\(key)|\(specs.count)|\(demoMode)"
        guard signature != sharedSignature else { return }
        sharedSignature = signature

        let source = AppDependencies(context: make(specs: specs, demoMode: demoMode).viewContext)
        let shared = AppDependencies.shared
        let sourceCadences = source.cadenceRepository.fetchAll()
        let sourceGroups = source.groupRepository.fetchAll()
        let cadences = shared.cadenceRepository.fetchAll()
        let groups = shared.groupRepository.fetchAll()

        for person in shared.personRepository.fetchAll() {
            try? shared.personRepository.delete(id: person.id)
        }
        for original in source.personRepository.fetchAll() {
            var person = original
            if let name = sourceCadences.first(where: { $0.id == original.cadenceId })?.name,
               let match = cadences.first(where: { $0.name == name }) {
                person.cadenceId = match.id
            }
            let names = Set(sourceGroups.filter { original.groupIds.contains($0.id) }.map(\.name))
            person.groupIds = groups.filter { names.contains($0.name) }.map(\.id)
            try? shared.personRepository.save(person)
        }
        if var settings = shared.settingsRepository.fetch() {
            settings.demoModeEnabled = demoMode
            settings.onboardingCompleted = true
            settings.proStatusEvaluated = true
            configure(&settings)
            try? shared.settingsRepository.save(settings)
        }
    }
}

// MARK: - Smoke preview

#Preview("Fixtures, home") {
    PreviewHost { context in
        PreviewHomeScreen(context: context)
    }
}
#endif
