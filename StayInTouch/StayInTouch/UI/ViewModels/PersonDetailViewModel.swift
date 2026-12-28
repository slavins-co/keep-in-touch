//
//  PersonDetailViewModel.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import Combine
import Foundation

@MainActor
final class PersonDetailViewModel: ObservableObject, ViewModelErrorHandling {
    /// Operating mode. `.preview` is used by the tutorial walkthrough to render
    /// PersonDetailView against an in-memory demo contact without touching the
    /// real repositories. All mutation methods early-return in `.preview` mode.
    enum Mode {
        case normal
        case preview(PreviewData)
    }

    struct PreviewData {
        let cadence: Cadence
        let cadences: [Cadence]
        let groups: [Group]
        let touchEvents: [TouchEvent]
        let phone: String?
        let email: String?
        let contactBirthday: Birthday?
    }

    @Published private(set) var person: Person
    @Published private(set) var cadence: Cadence?
    @Published private(set) var cadences: [Cadence] = []
    @Published private(set) var groups: [Group] = []
    @Published private(set) var availableGroups: [Group] = []
    @Published private(set) var touchEvents: [TouchEvent] = []
    @Published private(set) var phone: String?
    @Published private(set) var email: String?
    @Published private(set) var phoneNumbers: [ContactsFetcher.LabeledValue] = []
    @Published private(set) var emailAddresses: [ContactsFetcher.LabeledValue] = []
    /// The Contacts fetch has succeeded (or there is no linked contact), so
    /// a missing phone or email is known rather than not yet loaded (P18).
    @Published private(set) var contactInfoFetched = false
    @Published var contactBirthday: Birthday?
    @Published var quickActionMessage: String?
    @Published var showPhonePicker = false
    @Published var showEmailPicker = false
    /// What to do with the phone the user picks from `showPhonePicker`.
    /// Set by `routeAction` when a multi-phone contact triggers the dialog;
    /// cleared by `cancelPendingPhonePicker` when the dialog completes or cancels.
    private(set) var pendingPhoneRouting: PhoneRouting?

    let mode: Mode
    private let personRepository: PersonRepository
    private let cadenceRepository: CadenceRepository
    private let groupRepository: GroupRepository
    private let touchRepository: TouchEventRepository
    private let messengerAvailability: MessengerAvailabilityChecking
    /// Removal and Undo both go through this one store.
    private let removalStore: PersonRemovalStore
    /// Set once the person is deleted, alone or by "Erase all data"; later
    /// writes are ignored (#406, #407, #536).
    private(set) var isRemoved = false
    private var eraseObserver: AnyCancellable?
    /// The person before each log made here, by touch id, for `undoTouch`.
    private var clocksBefore: [UUID: BulkLogTouchUseCase.Clock] = [:]
    /// Notes were saved without a `.personDidChange` post (#407).
    private var hasQuietChanges = false
    private var changeObserver: AnyCancellable?
    /// True while this screen posts `.personDidChange` for its own save, which
    /// it already shows, so it doesn't reload on every edit.
    private var isPostingChange = false

    var isPreview: Bool {
        if case .preview = mode { return true }
        return false
    }

    /// Whether phone and email are known: previews carry theirs up front.
    var contactInfoLoaded: Bool { isPreview || contactInfoFetched }

    /// Never linked to Contacts: an import found no match, or had no access
    /// (#571). Sample people have no card to link.
    var needsContactLink: Bool {
        !isPreview && !person.isDemoData && !person.contactUnavailable && person.cnIdentifier == nil
    }

    init(
        person: Person,
        mode: Mode = .normal,
        personRepository: PersonRepository = AppDependencies.shared.personRepository,
        cadenceRepository: CadenceRepository = AppDependencies.shared.cadenceRepository,
        groupRepository: GroupRepository = AppDependencies.shared.groupRepository,
        touchRepository: TouchEventRepository = AppDependencies.shared.touchEventRepository,
        removalStore: PersonRemovalStore? = nil,
        messengerAvailability: MessengerAvailabilityChecking = SystemMessengerAvailability()
    ) {
        self.person = person
        self.mode = mode
        self.personRepository = personRepository
        self.cadenceRepository = cadenceRepository
        self.groupRepository = groupRepository
        self.touchRepository = touchRepository
        self.messengerAvailability = messengerAvailability
        self.removalStore = removalStore ?? RepositoryPersonRemovalStore(
            personRepository: personRepository,
            touchEventRepository: touchRepository
        )
        self.availableMessengers = messengerAvailability.availableMessengers()
        load()
        if case .normal = mode {
            AnalyticsService.track("person.viewed")
            changeObserver = NotificationCenter.default.publisher(for: .personDidChange)
                .sink { [weak self] note in self?.reloadAfterChange(to: note.object as? UUID) }
        }
        // An erase can land while this sheet is open. Its closing flush, or a
        // Contacts read still running, would save the person back (#536).
        eraseObserver = NotificationCenter.default.publisher(for: .dataDidErase).sink { [weak self] _ in
            self?.isRemoved = true
        }
    }

    convenience init(person: Person, dependencies: AppDependencies) {
        self.init(
            person: person,
            personRepository: dependencies.personRepository,
            cadenceRepository: dependencies.cadenceRepository,
            groupRepository: dependencies.groupRepository,
            touchRepository: dependencies.touchEventRepository,
            removalStore: dependencies.personRemovalStore
        )
    }

    func load() {
        if case let .preview(data) = mode {
            cadence = data.cadence
            cadences = data.cadences
            groups = data.groups
            availableGroups = []
            touchEvents = data.touchEvents
            phone = data.phone
            email = data.email
            contactBirthday = data.contactBirthday
            return
        }
        if let refreshed = personRepository.fetch(id: person.id) {
            person = refreshed
        }
        cadences = cadenceRepository.fetchAll()
        cadence = cadenceRepository.fetch(id: person.cadenceId)
        groups = groupRepository.fetchAll()
        availableGroups = groups.filter { !person.groupIds.contains($0.id) }
        touchEvents = fetchSortedEvents()
    }

    /// A connection logged from a reminder, Siri or Shortcuts while this
    /// screen is open (#538). `id` is nil when many people changed. The notes
    /// field keeps its own draft, so a reload never disturbs typing.
    private func reloadAfterChange(to id: UUID?) {
        guard !isRemoved, !isPostingChange, id == nil || id == person.id,
              // Removed: keep what is on screen while it closes.
              personRepository.fetch(id: person.id) != nil else { return }
        load()
    }

    func refreshContactInfo() async {
        if isPreview { return }
        guard let cnId = person.cnIdentifier else {
            phone = nil
            email = nil
            phoneNumbers = []
            emailAddresses = []
            contactBirthday = nil
            contactInfoFetched = true
            return
        }

        let fetchResult = await Task.detached(priority: .userInitiated) { () -> Result<ContactsFetcher.ContactInfo, Error> in
            do {
                let info = try ContactsFetcher.fetchContactInfo(identifier: cnId)
                return .success(info)
            } catch {
                return .failure(error)
            }
        }.value

        switch fetchResult {
        case .success(let info):
            phone = info.phone
            email = info.email
            phoneNumbers = info.phoneNumbers
            emailAddresses = info.emailAddresses
            contactBirthday = info.birthday.flatMap(Birthday.from(dateComponents:))
            contactInfoFetched = true
            if person.contactUnavailable {
                edit { $0.contactUnavailable = false }
            }
        case .failure(let error):
            phone = nil
            email = nil
            phoneNumbers = []
            emailAddresses = []
            contactBirthday = nil
            if case ContactsFetcherError.contactNotFound = error {
                if !person.contactUnavailable {
                    edit { $0.contactUnavailable = true }
                }
            } else {
                AppLogger.logError(error, category: AppLogger.viewModel, context: "PersonDetailViewModel.refreshContactInfo")
            }
        }
    }

    /// Returns the birthday to display: manual override takes precedence over CNContact birthday
    var displayBirthday: Birthday? {
        person.birthday ?? contactBirthday
    }

    /// The button that clears the birthday saved in the app, or nil when it
    /// would change nothing: without one of its own, the app shows the date
    /// from Contacts (#581). The editor saves no year, so years don't count.
    var clearBirthdayAction: ClearBirthdayAction? {
        guard let saved = person.birthday else { return nil }
        guard let contactBirthday else { return .remove }
        let isSameDay = saved.month == contactBirthday.month && saved.day == contactBirthday.day
        return isSameDay ? nil : .useContacts
    }

    /// The postmark cancelling the stamp: the newest logged touch, read from
    /// the events so a fresh start (no event, I19) never moves it (Q1, #454).
    var postmark: PostmarkContent? {
        PostmarkContent.newest(in: touchEvents)
    }

    /// P37: what the title block shows before a pending landing plays. A
    /// display snapshot only: every write still reads `person`.
    private struct HeldPostmark: Equatable {
        let postmark: PostmarkContent?
        let eventID: UUID?
        let person: Person
    }

    /// Set when the log sheet saves; the stamp keeps the previous postmark
    /// until the sheet has closed and the landing starts.
    @Published private var heldPostmark: HeldPostmark?

    var hasPendingLanding: Bool { heldPostmark != nil }

    /// What the stamp shows: during a pending landing, the postmark from
    /// before the log; otherwise the newest touch's.
    var shownPostmark: PostmarkContent? {
        if let heldPostmark { return heldPostmark.postmark }
        return postmark
    }

    /// The identity of the ring on the stamp: the newest touch's id, held
    /// with the postmark during a pending landing.
    var shownPostmarkEventID: UUID? {
        if let heldPostmark { return heldPostmark.eventID }
        return PostmarkContent.newestEvent(in: touchEvents)?.id
    }

    /// The person the status lines describe: during a pending landing, as
    /// they were before the log, so their change in place starts with the
    /// landing rather than under the closing sheet.
    var shownStatusPerson: Person {
        heldPostmark?.person ?? person
    }

    /// The log sheet's save (P37). Writes now (I2); on success the landing
    /// waits for the sheet's `onDismiss`. Quick actions use `saveNewTouch`
    /// and never land (I4).
    @discardableResult
    func logTouchFromSheet(method: TouchMethod, notes: String?, date: Date, timeOfDay: TimeOfDay? = nil) -> Bool {
        let before = HeldPostmark(
            postmark: postmark,
            eventID: PostmarkContent.newestEvent(in: touchEvents)?.id,
            person: person
        )
        guard logTouch(method: method, notes: notes, date: date, timeOfDay: timeOfDay) else { return false }
        heldPostmark = before
        return true
    }

    /// Releases a pending landing, so the stamp switches to the new postmark.
    /// Returns true when one was pending: the caller animates the switch.
    @discardableResult
    func startPendingLanding() -> Bool {
        guard heldPostmark != nil else { return false }
        heldPostmark = nil
        return true
    }

    func setBirthday(_ birthday: Birthday?) {
        edit { $0.birthday = birthday }
    }

    func setBirthdayNotificationsEnabled(_ enabled: Bool) {
        if isPreview { return }
        AnalyticsService.track("person.birthdayNotifications.toggled", parameters: ["enabled": String(enabled)])
        edit { $0.birthdayNotificationsEnabled = enabled }
    }

    func changeCadence(to cadenceId: UUID) {
        if isPreview { return }
        let updated = AssignCadenceUseCase().assign(person: personRepository.latest(person), to: cadenceId)
        // savePerson refreshes the cadence in-place when cadenceId changes.
        savePerson(updated)
    }

    func togglePause() {
        if isPreview { return }
        // The opposite of what the screen shows, which is what was tapped.
        let paused = !person.isPaused
        AnalyticsService.track(paused ? "person.paused" : "person.resumed")
        edit { $0.isPaused = paused }
    }

    func setNotificationsMuted(_ muted: Bool) {
        edit { $0.notificationsMuted = muted }
    }

    func setCustomBreachTime(_ time: LocalTime?) {
        edit { $0.customBreachTime = time }
    }

    func saveNextTouchNotes(_ notes: String?) {
        if isPreview || isRemoved { return }
        // Quiet: the notes card saves per typing pause, and the one
        // list reload happens when the card disappears (#407).
        edit(notify: false) { $0.nextTouchNotes = notes?.isEmpty == true ? nil : notes }
        hasQuietChanges = true
    }

    /// Posts the one list refresh for notes saved quietly while typing.
    func notifyPersonChanged() {
        if isPreview || isRemoved || !hasQuietChanges { return }
        hasQuietChanges = false
        postPersonDidChange()
    }

    func snooze(until date: Date) {
        if isPreview { return }
        AnalyticsService.track("person.snoozed")
        edit { $0.snoozedUntil = date }
    }

    func clearSnooze() {
        edit { $0.snoozedUntil = nil }
    }

    func setCustomDueDate(_ date: Date?) {
        if isPreview { return }
        AnalyticsService.track(date != nil ? "person.customDueDate.set" : "person.customDueDate.cleared")
        edit { $0.customDueDate = date }
    }

    func clearCustomDueDate() {
        setCustomDueDate(nil)
    }

    func restoreNotificationDefaults() {
        edit {
            $0.customBreachTime = nil
            $0.notificationsMuted = false
        }
    }

    func resumeAndUpdateLastTouch(date: Date?) {
        if isPreview || isRemoved { return }
        let (updated, touch) = ResumeTracking.resumed(personRepository.latest(person), lastTouchAt: date)
        if let touch {
            let saved: Void? = handleRepositoryWrite("PersonDetailViewModel.resumeAndUpdateLastTouch", fallback: .saveFailed("PersonDetail")) {
                try touchRepository.save(touch)
            }
            guard saved != nil else { return }
        }
        savePerson(updated)
        // Still paused, so a retry must not find this connection.
        if person.isPaused, let touch { try? touchRepository.delete(id: touch.id) }
        touchEvents = fetchSortedEvents()
    }

    func addGroup(_ group: Group) {
        if isPreview { return }
        guard !person.groupIds.contains(group.id) else { return }
        // savePerson refreshes availableGroups in-place when groupIds changes.
        edit { if !$0.groupIds.contains(group.id) { $0.groupIds.append(group.id) } }
    }

    /// "New group" from the group manager's empty state (P20): saves the
    /// group, then adds this person to it. False when the save failed.
    @discardableResult
    func createGroup(_ group: Group) -> Bool {
        if isPreview || isRemoved { return false }
        // Someone picked this color, so an import must not replace it (#547).
        var chosen = group
        chosen.modifiedAt = Date()
        let saved: Bool = handleRepositoryWrite("PersonDetailViewModel.createGroup", fallback: .saveFailed("PersonDetail")) {
            try groupRepository.save(chosen)
            return true
        } ?? false
        guard saved else { return false }
        groups = groupRepository.fetchAll()
        availableGroups = groups.filter { !person.groupIds.contains($0.id) }
        addGroup(group)
        return true
    }

    func removeGroup(_ group: Group) {
        // savePerson refreshes availableGroups in-place when groupIds changes.
        edit { $0.groupIds.removeAll { $0 == group.id } }
    }

    /// Returns true only when the touch event was saved, so the caller can
    /// fire the success haptic after the write rather than before it.
    @discardableResult
    func logTouch(method: TouchMethod, notes: String?, date: Date, timeOfDay: TimeOfDay? = nil) -> Bool {
        saveNewTouch(method: method, notes: notes, date: date, timeOfDay: timeOfDay) != nil
    }

    /// Like `logTouch`, but returns the event that was saved (nil when the
    /// save failed), so a quick-action Undo deletes exactly that touch and
    /// never an older real one (#369).
    @discardableResult
    func saveNewTouch(method: TouchMethod, notes: String?, date: Date, timeOfDay: TimeOfDay? = nil) -> TouchEvent? {
        if isPreview || isRemoved { return nil }
        let now = Date()
        let touch = TouchEvent(
            id: UUID(),
            personId: person.id,
            at: date,
            method: method,
            notes: notes,
            timeOfDay: timeOfDay,
            createdAt: now,
            modifiedAt: now
        )
        let newest = touchRepository.fetchMostRecent(for: person.id)
        let saved: Void? = handleRepositoryWrite("PersonDetailViewModel.logTouch", fallback: .saveFailed("PersonDetail")) {
            try touchRepository.save(touch)
        }
        guard saved != nil else { return nil }
        AnalyticsService.track("connection.logged", parameters: ["method": method.rawValue])

        // Newest-wins: a back-dated touch should not overwrite the
        // denormalized headline if a more recent touch already exists.
        let current = personRepository.latest(person)
        clocksBefore[touch.id] = BulkLogTouchUseCase.Clock(current, newest: newest)
        let updated = BulkLogTouchUseCase.applyTouch(to: current, event: touch, now: now)
        savePerson(updated)

        touchEvents = fetchSortedEvents()
        return touch
    }

    func updateTouch(_ touch: TouchEvent, method: TouchMethod, notes: String?, timeOfDay: TimeOfDay? = nil) {
        if isPreview || isRemoved { return }
        var updatedTouch = touch
        updatedTouch.method = method
        updatedTouch.timeOfDay = timeOfDay
        updatedTouch.notes = notes
        updatedTouch.modifiedAt = Date()
        handleRepositoryWrite("PersonDetailViewModel.updateTouch", fallback: .saveFailed("PersonDetail")) {
            try touchRepository.save(updatedTouch)
        }

        touchEvents = fetchSortedEvents()

        // The latest one, as the postmark reads it. The list's top line can be
        // an earlier one: it sorts a day by time of day (#582).
        if PostmarkContent.newestEvent(in: touchEvents)?.id == updatedTouch.id {
            edit {
                $0.lastTouchMethod = method
                $0.lastTouchNotes = notes
            }
        }
    }

    /// A delete from the history: the snooze and reminder date the log
    /// cleared stay cleared (I3).
    func deleteTouch(_ touch: TouchEvent) {
        deleteTouch(touch, before: nil)
    }

    /// The quick action's Undo (I4): deletes that touch and gives back what
    /// logging it replaced, a reset, snooze or reminder date included (#576).
    func undoTouch(_ touch: TouchEvent) {
        deleteTouch(touch, before: clocksBefore[touch.id])
    }

    private func deleteTouch(_ touch: TouchEvent, before: BulkLogTouchUseCase.Clock?) {
        if isPreview || isRemoved { return }
        AnalyticsService.track("connection.deleted")
        let deleted: Void? = handleRepositoryWrite("PersonDetailViewModel.deleteTouch", fallback: .deleteFailed("PersonDetail")) {
            try touchRepository.delete(id: touch.id)
        }
        guard deleted != nil else { return }
        touchEvents = fetchSortedEvents()

        // Shared with BulkLogTouchUseCase.reconcile, so Undo and
        // "Forgot someone?" take a log back the same way.
        // Re-read the person: the Undo toast can fire after this screen
        // closed, and the copy here may predate an edit made elsewhere.
        let updated = BulkLogTouchUseCase.takeBack(
            touch, from: personRepository.latest(person), before: before, remaining: touchEvents, now: Date()
        )
        savePerson(updated)
    }

    func relinkContact(cnIdentifier: String) {
        if isPreview { return }
        // One card is one person (I15): the next sync would give both its name.
        if let other = personRepository.otherPerson(linkedTo: cnIdentifier, than: person.id) {
            let name = other.shownName(showsNicknames: NicknameDisplayStore().showsNicknames)
            quickActionMessage = "Already linked to \(name)."
            return
        }
        AnalyticsService.track("person.contactRelinked")
        edit { $0.cnIdentifier = cnIdentifier }
        contactInfoFetched = false
        Task { await refreshContactInfo() }
    }

    func deletePerson() {
        _ = removePerson()
    }

    /// The use case Undo must run through, so restore hits the store the
    /// removal used.
    var removalUseCase: PersonRemovalUseCase {
        PersonRemovalUseCase(store: removalStore)
    }

    /// Deletes the person and their touch history now and returns a snapshot
    /// for the Home undo toast. Nil in preview mode or when the write fails
    /// (the failure toast is already shown).
    @discardableResult
    func removePerson() -> RemovedPerson? {
        if isPreview { return nil }
        AnalyticsService.track("person.deleted")
        let useCase = removalUseCase
        let removed = handleRepositoryWrite("PersonDetailViewModel.removePerson", fallback: .deleteFailed("PersonDetail")) {
            try useCase.remove(person)
        }
        // A pending notes draft flushes when the sheet closes; it must not
        // re-save the person who was just deleted (#407).
        if removed != nil { isRemoved = true }
        return removed
    }

    /// Resolves which messenger should handle a `.message` tap for the current person.
    /// Falls back to iMessage when no preference is set.
    var resolvedMessenger: PreferredMessenger {
        person.preferredMessenger ?? .iMessage
    }

    /// Messengers available on this device, used to build the long-press picker.
    /// Cached at init — `canOpenURL` results are stable for the app's lifetime.
    let availableMessengers: [PreferredMessenger]

    /// Persists the user's explicit messenger choice for this person.
    /// We store `nil` for `.iMessage` so a future global default can flip
    /// behavior without per-row migration.
    func setPreferredMessenger(_ messenger: PreferredMessenger) {
        if isPreview { return }
        let toStore: PreferredMessenger? = messenger == .iMessage ? nil : messenger
        guard person.preferredMessenger != toStore else { return }
        AnalyticsService.track("person.preferredMessenger.set", parameters: ["value": messenger.rawValue])
        edit { $0.preferredMessenger = toStore }
    }

    /// Self-heal: a sticky non-iMessage choice failed to open (likely uninstalled).
    /// Clear the preference and surface a one-time toast.
    func handleFailedMessengerOpen(messenger: PreferredMessenger) {
        if isPreview { return }
        if person.preferredMessenger == messenger && messenger != .iMessage {
            edit { $0.preferredMessenger = nil }
            quickActionMessage = "Couldn't open \(messenger.displayName). Falling back to iMessage."
        } else {
            quickActionMessage = "Couldn't open that on this device."
        }
    }

    // MARK: - Phone-action routing
    //
    // The Message and Call buttons share a phone-picker codepath: a contact
    // with multiple numbers stashes the routing intent (which messenger or
    // which call mode the user picked) and shows the picker dialog. When the
    // user picks a number, the View calls back with the routing + value to
    // produce the final URL. `PhoneRouting` encodes the three valid intents
    // so the View doesn't have to coordinate three separate state fields.

    /// What the user wants to do with a phone number once one is selected.
    enum PhoneRouting: Equatable {
        case call
        case faceTime
        case message(explicit: PreferredMessenger?)

        /// TouchMethod to log when this routing succeeds.
        ///
        /// `.call` always logs `.call`; `.faceTime` always logs `.facetime`.
        /// `.message(explicit:)` delegates to `PreferredMessenger.touchMethod`
        /// — after #299 all three text-medium messengers (iMessage, WhatsApp,
        /// Signal) log as `.text`, with the per-contact app preference
        /// preserved on `Person.preferredMessenger`. The `defaultMessenger:`
        /// parameter is retained so the routing→logging boundary stays
        /// explicit at every call site — if a new non-text messenger is
        /// added later that should log distinctly, the contract is already
        /// in place to surface the resolved messenger here.
        func resolvedTouchMethod(defaultMessenger: PreferredMessenger) -> TouchMethod {
            switch self {
            case .call: return .call
            case .faceTime: return .facetime
            case .message(let explicit): return (explicit ?? defaultMessenger).touchMethod
            }
        }
    }

    /// Routes a phone action. Returns the URL when the contact has a single
    /// number; otherwise stashes the routing intent and triggers the phone
    /// picker (`showPhonePicker = true`) — the View's confirmationDialog
    /// callback then resolves via `routeActionWithValue`.
    func routeAction(_ routing: PhoneRouting) -> URL? {
        if isPreview { return nil }
        quickActionMessage = nil
        if phoneNumbers.count > 1 {
            pendingPhoneRouting = routing
            showPhonePicker = true
            return nil
        }
        guard let phone else {
            quickActionMessage = "No phone number found."
            return nil
        }
        return buildPhoneActionURL(routing: routing, phone: phone)
    }

    /// Resolves a phone action against a specific number (post-picker).
    func routeActionWithValue(_ routing: PhoneRouting, value: String) -> URL? {
        if isPreview { return nil }
        quickActionMessage = nil
        return buildPhoneActionURL(routing: routing, phone: value)
    }

    /// Clears any pending phone-picker state. Called when the View dismisses
    /// or completes the picker dialog. Keeps `PhoneRouting` state encapsulated.
    func cancelPendingPhonePicker() {
        pendingPhoneRouting = nil
    }

    /// Email is its own codepath — it has its own value picker (multi-email
    /// contact) and doesn't share state with phone actions.
    func openEmailAction() -> URL? {
        if isPreview { return nil }
        quickActionMessage = nil
        if emailAddresses.count > 1 {
            showEmailPicker = true
            return nil
        }
        guard let email else {
            quickActionMessage = "No email address found."
            return nil
        }
        return buildEmailURL(email: email)
    }

    func openEmailActionWithValue(_ value: String) -> URL? {
        if isPreview { return nil }
        quickActionMessage = nil
        return buildEmailURL(email: value)
    }

    private func buildPhoneActionURL(routing: PhoneRouting, phone: String) -> URL? {
        let url: URL?
        let label: String
        switch routing {
        case .call:
            url = CallerRouter.telURL(phone: phone)
            label = "tel"
        case .faceTime:
            url = CallerRouter.faceTimeURL(phone: phone)
            label = "facetime"
        case .message(let explicit):
            let messenger = explicit ?? resolvedMessenger
            url = MessengerRouter.url(for: messenger, phone: phone)
            label = messenger.rawValue
        }
        if url == nil {
            AppLogger.logWarning("Failed to create \(label) URL for a contact", category: AppLogger.viewModel, privateDetail: person.id.uuidString)
            quickActionMessage = "Couldn't read that phone number."
        }
        return url
    }

    private func buildEmailURL(email: String) -> URL? {
        guard let encoded = email.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "mailto:\(encoded)") else {
            AppLogger.logWarning("Failed to create mailto URL for a contact", category: AppLogger.viewModel, privateDetail: person.id.uuidString)
            return nil
        }
        return url
    }

    /// Changes one thing about the stored person and saves it (#538).
    private func edit(notify: Bool = true, _ change: (inout Person) -> Void) {
        if isPreview || isRemoved { return }
        var updated = personRepository.latest(person)
        change(&updated)
        updated.modifiedAt = Date()
        savePerson(updated, notify: notify)
    }

    private func postPersonDidChange() {
        isPostingChange = true
        defer { isPostingChange = false }
        NotificationCenter.default.post(name: .personDidChange, object: person.id)
    }

    /// Persists `updated` and refreshes only the derived state whose inputs
    /// actually changed. Avoids the prior `load()` cascade (refetch of person +
    /// cadences + groups + touch events) on every keystroke-grade mutation
    /// (toggle pause, mute, custom breach time, etc.). Posts
    /// `.personDidChange` so downstream observers (NotificationScheduler,
    /// HomeView, ContactsListView) still see every mutation — the debounce on
    /// the scheduler side coalesces bursts without dropping any.
    private func savePerson(_ updated: Person, notify: Bool = true) {
        if isRemoved { return }
        let previous = person
        handleRepositoryWrite("PersonDetailViewModel.savePerson", fallback: .saveFailed("PersonDetail")) {
            try personRepository.save(updated)
            person = updated

            // Only re-derive caches whose inputs actually changed.
            if previous.cadenceId != updated.cadenceId {
                cadence = cadenceRepository.fetch(id: updated.cadenceId)
            }
            if previous.groupIds != updated.groupIds {
                availableGroups = groups.filter { !updated.groupIds.contains($0.id) }
            }

            if notify { postPersonDidChange() }
        }
    }

    private func fetchSortedEvents() -> [TouchEvent] {
        let calendar = Calendar.current
        return touchRepository.fetchAll(for: person.id).sorted {
            let day0 = calendar.startOfDay(for: $0.at)
            let day1 = calendar.startOfDay(for: $1.at)
            if day0 != day1 { return day0 > day1 }
            return ($0.timeOfDay?.sortOrder ?? 0) > ($1.timeOfDay?.sortOrder ?? 0)
        }
    }
}

/// Which quick-action card the user tapped. Thin intent enum exchanged
/// between the View and ViewModel; routing logic translates this into
/// `PhoneRouting` (Message/Call) or the email codepath.
enum QuickActionType {
    case message
    case call
    case email
}
