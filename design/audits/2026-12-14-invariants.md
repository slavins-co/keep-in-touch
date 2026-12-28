# Keep In Touch - core-function invariants (redesign guardrails)

Cited against `origin/main` at `bd4f80d` (2026-12-14); `feature/design-audit` adds only docs on top, so the line numbers hold. Paths are relative to `StayInTouch/StayInTouch/` unless they start with `KeepInTouchWidget/`, `StayInTouchTests/` or `StayInTouchUITests/` (all under `StayInTouch/`).

**Status: draft for Brad to confirm (Round 1, decision R1.2).** Spot-checked by the main session against the code: the model is v11, the Overdue intent used its own query (`CoreDataPersonRepository.fetchOverdue`, removed in #438), and the `LOG_CONNECTION` action has no `.foreground` option.

Tags: **[UI-ADJACENT]** = a visual redesign could break this by accident. **[CHECK]** = the current behaviour looks like a bug or drift; it is frozen here so the redesign doesn't change it silently, but it may deserve its own fix.

Naming reminder: Core Data `Group` = domain `Cadence` ("Frequency" in the UI); Core Data `Tag` = domain `Group`; `PersonEntity.groupId` = `Person.cadenceId`; `groupAddedAt` = `cadenceAddedAt`; `tagIds` = `groupIds`.

---

## Jobs the app does

**I1. Newest touch wins the headline.** Every logging path writes a `TouchEvent` and then updates `Person.lastTouchAt/Method/Notes` only when the new event is at least as recent as the current `lastTouchAt`. That covers the detail log sheet, Home swipe, bulk log, quick actions, Siri and the notification action. When the headline changes, it also clears `snoozedUntil` and `customDueDate`; a back-dated touch clears neither.
Source: `UseCases/BulkLogTouchUseCase.swift:244-256`; callers `UI/ViewModels/PersonDetailViewModel.swift:375`, `UI/ViewModels/HomeViewModel.swift:215-237`, `AppIntents/IntentActions.swift:80`, `App/LogConnectionActionHandler.swift:56`.

**I2. Logging a touch.** A touch records:
- a method from exactly six: Text, Call, IRL (shown as "In person"), Email, FaceTime, Other;
- optional notes, capped at 500 characters in the UI. A longer note from a shortcut or a file stays whole when it is edited (#580);
- a date of today or earlier (no future dates);
- an optional time of day: Morning, Afternoon or Evening.

The single-log sheet defaults to Text and today; the bulk sheet defaults to IRL. If the save fails, the sheet stays open with the typed notes and shows "Couldn't save". The success haptic and toast fire only after the write succeeds. [UI-ADJACENT]
Source: `Domain/ValueObjects/TouchMethod.swift:10-24`, `Domain/ValueObjects/TimeOfDay.swift:10-22`, `UI/Views/PersonDetail/LogTouchModal.swift:13-16,29,44-53`, `UI/Views/Bulk/BulkLogTouchModal.swift:75,86,105-111`, `UI/Views/PersonDetail/TouchEditorForm.swift:25`, `UI/Views/MainTabView.swift:189,381-393`, `UI/Views/Home/HomeView.swift:388-395`.

**I3. Editing and deleting touches.**
- Editing can change method, notes and time of day, never the date. If the edited event has the latest date and time, the headline method and notes follow (#582).
- Deleting needs a confirmation ("This can't be undone"). Afterwards the headline is recomputed from the remaining events: the newest wins, or all three fields go to nil. When the deleted event isn't the one that set `lastTouchAt`, `lastTouchAt` stays, so a fresh start survives (#576); the method and notes still go if they were the deleted event's.
- A delete never restores a snooze or a custom due date. Undo (I4) and "Forgot someone?" (I7) do.
- History is ordered by calendar day (newest first), then time of day (Evening, Afternoon, Morning, none).

Source: `UI/ViewModels/PersonDetailViewModel.swift:382-421,647-655`, `UseCases/BulkLogTouchUseCase.swift:269-282`, `UI/Views/PersonDetail/EditTouchModal.swift:22`, `UI/Views/PersonDetail/PersonDetailView.swift:351-353,365`.

**I4. Quick actions log automatically, with Undo.**
- Message, Call, FaceTime and Email open the system URL. Only when iOS accepts the URL does the app log a touch, dated now.
- Method mapping: Call → Call, FaceTime → FaceTime, Email → Email, and iMessage, WhatsApp or Signal → Text.
- The log arms an Undo that deletes exactly that touch and puts back the last touch, snooze and custom due date it replaced; a snooze or date chosen since wins (#576).
- Several numbers or addresses bring up a picker.
- An explicitly chosen messenger is remembered (iMessage is stored as nil). A remembered messenger that fails to open resets to iMessage.
- Quick actions are disabled while the contact is unavailable.

[UI-ADJACENT]
Source: `UI/Views/PersonDetail/PersonDetailView.swift:107-108,494-567`, `UI/ViewModels/PersonDetailViewModel.swift:473-497,525-586`, `Domain/ValueObjects/PreferredMessenger.swift:37-41`.

**I5. Logging from a Home row.** Each Home row offers three ways to open the log sheet for that person:
- a leading full swipe "Log";
- a context menu with Log and Open;
- a VoiceOver custom action "Log connection".

The context menu and VoiceOver action are hidden during multi-select. The save goes through `BulkLogTouchUseCase.execute` for one id (newest-wins). [UI-ADJACENT]
Source: `UI/Views/Home/HomeView.swift:254-278`, `UI/ViewModels/HomeViewModel.swift:215-237`.

**I6. Bulk log (one catch-up for many people).**
- Select mode on Home or Contacts shares one selection.
- Entering select mode is free; the commit is Pro-gated (paywall source `bulk_log`).
- The commit writes one event per selected person with the same method, notes, date and time of day, and applies newest-wins per person.
- People who no longer exist are skipped and counted in the toast.
- If saving the people fails, the events just written are deleted again so a retry starts clean.

Source: `UI/Views/MainTabView.swift:215-237`, `UseCases/BulkLogTouchUseCase.swift:61-120`.

**I7. "Forgot someone?" edits the batch rather than adding to it.**
- After a bulk commit, the toast offers "Forgot someone?". It re-enters select mode with the final people pre-selected and the form pre-filled.
- The next commit deletes every event from the prior pass and writes fresh events for the final selection. Everyone in the prior pass first goes back to how they were before it, snooze and due date included. The final selection is then logged as in I1, so someone added loses their snooze and due date like anyone else (#576). A snooze or date chosen since the prior pass stays.
- A failed write, of the events or of the people, restores the deleted events from a snapshot.
- Leaving select mode by any route drops the batch context.
- Recent groups store the final set, not the union.

[UI-ADJACENT]
Source: `UI/Views/MainTabView.swift:71-79,273-394`, `UseCases/BulkLogTouchUseCase.swift:141-233`.

**I8. Each person has exactly one cadence.**
- A cadence is `frequencyDays` (1-365) plus `warningDays` (0 to frequency − 1). Shortening the frequency in its form lowers the warning to fit (#594).
- The seeded defaults are Weekly 7/2, Bi-Weekly 14/3, Monthly 30/5 and Quarterly 90/10.
- Moving a person to a different cadence resets `cadenceAddedAt` to now. Re-assigning the same cadence only fills a missing anchor.

Source: `Data/CoreData/DefaultDataSeeder.swift:46-67`, `UI/Views/Settings/CadenceEditorSheet.swift:44-51,78-90`, `UseCases/AssignCadenceUseCase.swift:17-31`.

**I9. Managing cadences.**
- Creating a cadence is Pro; editing an existing one is free.
- A cadence marked `isDefault` cannot be deleted.
- Deleting a cadence first moves its people to the default cadence (or to the first remaining one) and resets their `cadenceAddedAt`.
- "Make default" clears `isDefault` on every other cadence.
- Saving or deleting one updates Home, the reminders and the widgets right away. If its people can't be moved, it isn't deleted (#579).

Source: `UI/ViewModels/ManageCadencesViewModel.swift:51-100`, `UI/Views/Settings/ManageCadencesView.swift:49-57,73-80`.

**I10. Groups (labels) are many-to-many.**
- Groups are seeded as Work, Family, Friend and Mentor, only when there are no frequencies either: a new install, or after "Erase all data". Deleted ones stay deleted (#589).
- Deleting a group first removes its id from every person, then deletes it.
- Groups drive the Home group filter and the Home search.

Source: `Data/CoreData/DefaultDataSeeder.swift:69-87`, `UI/ViewModels/ManageGroupsViewModel.swift:60-83`, `UI/ViewModels/PersonDetailViewModel.swift:324-341`.

**I11. Snooze.**
- Setting a snooze is Pro: presets 3, 7 or 14 days, or a picked date of today or later.
- While `snoozedUntil` > now, the person counts as on track and gets no overdue or due-soon reminders.
- A newer logged touch clears the snooze. Removing a snooze is always free.

Source: `UI/Views/PersonDetail/PersonSettingsSection.swift:131-138,202-231`, `UI/ViewModels/PersonDetailViewModel.swift:255-270`, `Shared/FrequencyCalculatorProtocols.swift:29-32`, `UI/Views/PersonDetail/PersonDetailView.swift:328-329,387-388`.

**I12. Pause and resume.**
- Pausing is Pro; resuming is free.
- Paused people are left out of Home, reminder notifications, widgets and the Overdue/Due-Soon intents.
- They still count toward the free cap and still appear in the Contacts tab as "Paused".
- Resuming asks "When did you last connect?" with Today, Pick Date or Skip. Today and Pick Date write a touch (method Other, notes "Resumed tracking") and set the headline directly, bypassing newest-wins. Resume on the person's page and in Settings > Paused do the same (#577). An answer at least as recent as the last touch also clears the snooze and custom due date.

Source: `UI/ViewModels/PersonDetailViewModel.swift:210-217,294-322`, `UI/Views/PersonDetail/PersonDetailView.swift:346-350,364,391-392`, `UI/ViewModels/PausedContactsViewModel.swift`, `UseCases/ResumeTracking.swift`, `UseCases/PersonStatusService.swift:66`, `UI/Views/Home/ContactRowStatus.swift:34-36`, `Shared/ProConfig.swift:16-20`.

**I13. Custom due date.**
- Setting one is Pro, with a date of today or later. Clearing is free.
- While set, its start of day fully replaces the cadence-based due date; it does not combine with it.
- A newer logged touch clears it.

Source: `Shared/FrequencyCalculator.swift:119-127`, `UI/ViewModels/PersonDetailViewModel.swift:272-283`, `UI/Views/PersonDetail/PersonDetailView.swift:330-331,389-390`.

**I14. Birthdays.**
- A birthday set in the app overrides the one in Contacts. Contacts sync fills `Person.birthday` only when it is nil. The editor offers "Use Contacts birthday" when the two differ, "Remove birthday" when Contacts has none, and neither when there is nothing to clear (#581).
- Each person has a birthday-notification toggle (default on).
- A Feb 29 birthday is observed on Feb 28 in non-leap years.

Source: `UI/ViewModels/PersonDetailViewModel.swift:181-201`, `Utilities/Helpers/ContactsSyncService.swift:88-91`, `Shared/Birthday.swift:54-63,84-112`.

**I15. Adding people from Contacts.**
- Entry points: onboarding, Settings "Add from Contacts", the Home empty state, and the Contacts tab empty state (#458).
- A contact that is already imported (same `cnIdentifier`) never becomes a second person.
- A contact with no name isn't offered (#574).
- Each new person gets a cadence (onboarding preselects Monthly; otherwise the default cadence) and a "last talked" seed:

  | Seed | Recorded as |
  |---|---|
  | This week | −3 days |
  | Within 2 weeks | −10 days |
  | This month | −21 days |
  | A few months ago | −2 months |
  | 6+ months ago | −6 months |
  | Can't remember | no touch |

- A seed writes a touch with method Other at that date.
- "Can't remember" people get first due dates spread across one cadence period starting tomorrow, so nobody is overdue on day 0.
- If nobody could be saved, "Couldn't save changes. Please try again." shows; the "Imported N contacts" toast, the "Last synced" date and the list stay as they were (#575).

Source: `UseCases/ContactImportService.swift:69-189`, `Domain/ValueObjects/LastTouchOption.swift:8-32`, `UI/ViewModels/OnboardingViewModel.swift:467-473`.

**I16. Contacts sync.**
- Sync runs when the Contacts store changes (0.5 s debounce) and on Home pull-to-refresh. It runs only if access is already granted and never shows the permission prompt.
- For each linked person it updates name, nickname and initials, fills a missing birthday, and clears `contactUnavailable`.
- A missing contact sets `contactUnavailable = true`. Sync never deletes a person or clears `cnIdentifier`.
- A failed or empty fetch while people are linked changes nothing.
- Opening a person re-checks the link, and Link to Contact stores a new `cnIdentifier`, unless another tracked person has that card (#571). Someone with no link gets the button too, except sample people.

Source: `Utilities/Helpers/ContactsSyncService.swift:18-127`, `Utilities/Helpers/ContactsChangeObserver.swift:20-56`, `UI/ViewModels/HomeViewModel.swift:135-148`, `UI/ViewModels/PersonDetailViewModel.swift:129-179,423-431`.

**I17. Removing a person, with Undo.**
- Remove confirms first, then hard-deletes the person and all their touch events in one save.
- The detail screen closes, and the Home toast offers Undo, which restores the snapshot. Removal never waits on the sheet staying open.

Source: `UseCases/PersonRemovalUseCase.swift:15-28`, `Data/CoreData/Repositories/CoreDataPersonRemovalStore.swift:21-85`, `UI/Views/PersonDetail/PersonDetailView.swift:355,366,604-628`. [UI-ADJACENT]

**I18. Search and filter.**
- Home search is debounced 300 ms (clearing it applies at once, #593) and capped at 100 characters. It matches display name, nickname or any group name (case-insensitive contains).
- Home filters by one frequency and/or one group. "Clear filters" resets both, and a filter goes when its group or frequency is deleted (#579).
- Contacts tab search matches name and nickname only. That list is alphabetical with A-Z sections (accents ignored, "#" for non-letters and last) and includes paused people.

Source: `UI/ViewModels/HomeViewModel.swift:120-133,174-207`, `UI/Views/Home/HomeView.swift:36,113-118,337-367`, `UI/ViewModels/ContactsListViewModel.swift:69-95`.

**I19. Fresh start.**
- The prompt appears when someone tracks at least 5 people (not counting sample data), and either:
  - the overdue share is at least 80%, 70% or 60% (for fewer than 10, fewer than 20, or 20+ people), or
  - the app hasn't been opened for 14 days or more.
- A dismissal holds the prompt off for 30 days.
- Accepting, or "reset all frequencies" in Settings, sets `lastTouchAt` = now for every tracked person, paused included, without writing touch events. It clears a custom due date of today or earlier and keeps a later one (#576).

Source: `UseCases/FreshStartDetector.swift:39-85`, `UI/ViewModels/HomeViewModel.swift:309-349`, `UI/ViewModels/SettingsViewModel.swift:327-352`.

**I20. Sample (demo) data.**
- Turning it on seeds 25 fixed-name people with `isDemoData = true`, alongside real data. It does nothing if sample people already exist.
- Turning it off deletes the sample people and their events.
- In onboarding, the "sample data" path seeds them, and choosing real contacts discards them.

Source: `UI/ViewModels/SettingsViewModel.swift:257-261,293-304`, `Data/CoreData/DemoDataSeeder.swift:19-98`, `UI/ViewModels/OnboardingViewModel.swift:309-321,446-450,520-549`.

**I21. Export (free) and import (Pro).**
- Export writes JSON version 3 (cadences, groups, and people with everything they have, including touch events), or two CSVs (contacts, history). What stays out of the JSON, and why: `tasks/plans/2026-12-23-546-spec.md` (#546).
- JSON import:
  - merges cadences and groups by name; on a match the file's settings win only if the app's one was never edited (`modifiedAt == createdAt`), and a default chosen in the file comes back only if none was chosen here (#547);
  - gives new people fresh UUIDs, and matches each existing person to one entry in the file at most: by internal UUID, then as someone an earlier import restored (same name and creation date), then by a Contacts card or name only they have, or the user's resolution; afterwards links a new person to the one Contacts card with their name only when nobody else has it or matches it (#567);
  - never trusts a `cnIdentifier` from the file;
  - brings back someone without a name as "No name" when they have a history, and skips them when they don't (#574); that name never replaces one in the app or matches a contact, and linking them to a card without a name keeps it. A second import finds them only while they are still called "No name" and one history holds all of the other; otherwise they come in again, since a second copy is better than two people's data on one;
  - skips events the app already has, by person + day + method + notes, one for one, so two of a kind on one day both come back (#566), and never adds a second copy of one without a note that was edited here since; the rest get fresh event UUIDs;
  - for someone already in the app, never clears a value, keeps the newer last contact, and fills in notes, snooze, due date and reminder settings only where they are empty (#546);
  - still reads the legacy keys `groupId`, `groupName`, `tagIds` and `tagNames`;
  - counts only what was saved, and after any failed save shows "Import failed", never "Import complete" or the success toast and haptic; without the people it saves no history (#575).
- An export that can't be written in full (both files, for CSV) shows an error toast and no share sheet, and leaves no file behind (#575).

Source: `UseCases/DataExportService.swift:31-139`, `UseCases/ExportModels.swift:127-176`, `UseCases/DataImportService.swift:23-28,107-114,309-460`, `UI/Views/Settings/DataSettingsView.swift:166-174`.

**I22. Onboarding outcome and permissions.**
- Onboarding always ends with `onboardingCompleted = true` and the tour marked as seen, whether notification permission was granted or not. That flag switches the root from onboarding to the main tabs.
- Denying Contacts access leads to a "Contacts required" path that can still finish with zero people, or with sample data. Limited Contacts access counts as access.
- Granted notifications turn on `notificationsEnabled`.
- Every way to the notifications step first asks about anonymous usage stats, once: two equal answers, nothing pre-selected, and neither holds up onboarding (#570).
- Quitting after the picked people are saved but before finishing reopens onboarding at the notifications step, or at the usage stats question if it hasn't been answered (#587). Sample people don't count.

[UI-ADJACENT]
Source: `UI/ViewModels/OnboardingViewModel.swift:255-321,420-440,511-518,551-573`, `UI/Views/ContentView.swift:20-28`.

## Status logic

**I23. One status function, fixed precedence.** `FrequencyCalculator.status` checks, in order:
1. Paused → on track.
2. Snoozed (`snoozedUntil` > now) → on track.
3. No matching cadence → on track.
4. No due date → unknown.
5. `daysUntilDue` ≤ 0 → overdue, so "due today" counts as overdue.
6. `daysUntilDue` ≤ the cadence's `warningDays` → due soon.
7. Otherwise → on track.

Days are calendar-day differences between start-of-day dates in the current time zone.
Source: `Shared/FrequencyCalculator.swift:37-57,185-188`.

**I24. Due date.** The due date is the start of day of `customDueDate` if one is set. Otherwise it is start-of-day(effective last touch) + `frequencyDays`. The effective last touch is `lastTouchAt ?? cadenceAddedAt`, so people with nothing logged are still scheduled from when they joined their cadence.
Source: `Shared/FrequencyCalculator.swift:105-133`.

**I25. Due-soon comes from the cadence, and everything uses the same calculator.**
- The due-soon window is each cadence's `warningDays`. `AppSettings.dueSoonWindowDays` (stored, default 3) is read by no status logic.
- One calculator feeds Home buckets, row text, widgets, notification classification, the CSV status column and both query intents (Overdue joined in #438).
- The widget passes `groupAddedAt` as `cadenceAddedAt`.

Source: `Shared/FrequencyCalculator.swift:53`, `UseCases/PersonStatusService.swift:53-84`, `Shared/WidgetDataProvider.swift:478-510`, `Notifications/NotificationClassifier.swift:38-56`, `UseCases/DataExportService.swift:78-85`.

**I26. Home buckets and their order.** Paused and unknown people are left out.

| Bucket | Who | Order |
|---|---|---|
| Overdue | overdue | days overdue (most first), then oldest effective last touch, then name |
| Due soon | due soon | days until attention (soonest first), then oldest effective last touch, then name |
| On track (snoozed included) | on track | same as Due soon |

"Days until attention" for a snoozed person is the later of their due date and the snooze end.
Source: `UseCases/PersonStatusService.swift:53-122`.

**I27. Status is stated in words, and empty states never over-claim.**
- A row's due text follows this precedence: Paused → Snoozed → Overdue by N / Due today / Due tomorrow / Due in N.
- Attention emphasis appears only for overdue and due soon.
- "Last talked …" comes only from `lastTouchAt`; the cadence anchor is never shown as a contact.
- The caught-up message (Home and widget) appears only when someone has a logged touch, nobody is due, and no search or filter is active. It never claims the user reached out to anyone.

[UI-ADJACENT]
Source: `UI/Views/Home/ContactRowStatus.swift:31-90`, `Shared/FrequencyCalculator.swift:140-153`, `UI/ViewModels/HomeViewModel.swift:43-51`, `Shared/WidgetDataProvider.swift:284-293`.

## Data model

**I28. The schema is frozen at v12.** The current model is `StayInTouch_v12` (since #570). Entity names, class names, attribute names, types and optionality stay as they are:
- Person (26 attributes)
- Group (= Cadence)
- Tag (= Group)
- TouchEvent
- AppSettings, including `isGrandfathered`, `proStatusEvaluated` and `analyticsAnswered`

Model versions v1-v12 stay in the bundle. `usedWithCloudKit="false"`.
Source: `Shared/StayInTouch.xcdatamodeld/.xccurrentversion`, `Shared/StayInTouch.xcdatamodeld/StayInTouch_v11.xcdatamodel/contents:2-86`.

**I29. Stored values keep their spelling.** Display names may change; what is written to disk may not:
- TouchMethod: "Text", "Call", "IRL", "Email", "FaceTime", "Other"
- TimeOfDay: "Morning", "Afternoon", "Evening"
- NotificationGrouping: `per_person`, `per_type`, `per_day`
- Theme: `dark`, `light`, `system`
- DayOfWeek: lowercase names
- PreferredMessenger: `iMessage`, `whatsapp`, `signal`
- LocalTime and Birthday as JSON strings
- `tagIds` as a secure-unarchived `[UUID]`

Source: `Domain/ValueObjects/TouchMethod.swift:10-16`, `Domain/ValueObjects/TimeOfDay.swift:10-13`, `Domain/ValueObjects/NotificationGrouping.swift:10-13`, `Domain/ValueObjects/Theme.swift:10-13`, `Domain/ValueObjects/PreferredMessenger.swift:10-13`, `Data/CoreData/Mappings/PersonEntity+Mapping.swift:21-39,58-78`.

**I30. Links are UUIDs, not relationships, and the app keeps them consistent itself.**
- The links: `Person.groupId` → Group (Cadence) `id`; `Person.tagIds` → Tag `id`; `TouchEvent.personId` → Person `id`.
- The app enforces consistency itself: deleting a cadence reassigns its people, deleting a group strips its id from people, and removing a person deletes their events.
- Every person query filters `isTracked == YES`. No code path sets it to false.

Source: `StayInTouch_v11.xcdatamodel/contents:10-11,53` (no relationship elements), `UI/ViewModels/ManageCadencesViewModel.swift:74-100`, `UI/ViewModels/ManageGroupsViewModel.swift:60-83`, `Data/CoreData/Repositories/CoreDataPersonRemovalStore.swift:21-58`, `Data/CoreData/Repositories/CoreDataPersonRepository.swift:185-190`.

**I31. Migration is lightweight only.**
- The app migrates the store automatically, with an inferred mapping. The widget opens the same store with migration turned off, so the app has to migrate first.
- A schema change therefore has to be a new model version that adds optional (or defaulted) attributes.
- A legacy store is moved into the App Group once.
- If migration fails, the "Data Update Required" reset alert appears. If the build is missing the App Group, the alert offers no reset (since #550).

Source: `Data/CoreData/CoreDataStack.swift:86-150`, `KeepInTouchWidget/WidgetCoreData.swift:31-32`, `App/StayInTouchApp.swift:87-94`.

**I32. AppSettings is a single row with fixed defaults.**
- The id is always `00000000-0000-0000-0000-000000000001`.
- Defaults:
  - theme: system
  - notifications: off
  - reminders: 18:00
  - digest: off, Friday 18:00
  - grouping: `per_type`
  - birthday notifications: off, at 09:00, firing even when paused or snoozed
  - analytics: off, not answered (#570)
  - hide names: off
  - badge includes due soon: off
  - `dueSoonWindowDays`: 3

Source: `Domain/Entities/AppSettings.swift:11`, `Data/CoreData/DefaultDataSeeder.swift:89-105`, `Data/CoreData/Mappings/AppSettingsEntity+Mapping.swift:14-28`, `StayInTouch_v11.xcdatamodel/contents:70-85`.

**I33. Sample data stays out of anything shared or counted.** `isDemoData` people are excluded from:
- the free-cap count;
- widget people, counts and birthdays;
- the App Group birthday cache;
- fresh-start math;
- exports, JSON and CSV (#573; before, they were included and an import made them real).

They do appear in Home and Contacts, and they are scheduled for notifications. [CHECK: sample people can trigger real reminders.]
Source: `Data/CoreData/Repositories/CoreDataPersonRepository.swift:175-181`, `Shared/WidgetDataProvider.swift:399-442`, `UseCases/BirthdayCacheRefresher.swift:49`, `UI/ViewModels/HomeViewModel.swift:331-332`, `Notifications/NotificationScheduler.swift:247`.

**I34. Phone numbers and emails are never stored.** They are not on Person, not in export, not in `PersonAppEntity` and not in the App Group. They are read from Contacts by `cnIdentifier` each time a detail screen opens.
Source: `Domain/Entities/Person.swift:15-53`, `UI/ViewModels/PersonDetailViewModel.swift:129-179`, `AppIntents/PersonAppEntity.swift:8-10`, `UseCases/ExportModels.swift:112-125`.

## Notifications

**I35. The schedule is rebuilt from scratch.**
- `scheduleAll` removes every pending request and re-adds the whole set. Runs never overlap.
- It runs:
  - at launch;
  - on foreground: the scene becoming active after being in the background, or a first activation more than 60 s after the launch schedule;
  - in the background refresh `com.slavins.keepintouch.refresh` (earliest 6 h later, resubmitted each run);
  - 1 s after the last `.personDidChange` or `.settingsDidChange`.

Source: `Notifications/NotificationScheduler.swift:177-216,476-478`, `App/AppDelegate.swift:20-35,72-106`, `App/ForegroundActivationTracker.swift:18-46`, `App/StayInTouchApp.swift:76-86`, `Info.plist` (`BGTaskSchedulerPermittedIdentifiers`).

**I36. Who gets a reminder, and of which type.**
- Eligible: tracked, not paused, not muted, not snoozed.
- Type: `daysUntilDue` < 0 → overdue; = 0 → due today; 1 to `warningDays` → due soon.
- Mute (free) also silences that person's birthday reminder.
- A person with a custom reminder time (Pro to set) gets their own daily request at that time and is left out of the grouped ones. "Restore defaults" clears both mute and custom time.

Source: `Notifications/NotificationClassifier.swift:43-77`, `Notifications/NotificationScheduler.swift:247-271,482-502,520`, `UI/ViewModels/PersonDetailViewModel.swift:219-233,285-292`.

**I37. How reminders are grouped.** Every reminder request repeats daily at the reminder time (hour and minute only).

| Setting | Requests |
|---|---|
| By Urgency (`per_type`, default) | up to three: `daily_due_today`, `daily_overdue`, `daily_due_soon` |
| By Day (`per_day`) | one: `daily_combined` |
| By Person (`per_person`) | one per person: `<type>_<uuid>` |

The `PERSON_REMINDER` category is attached only when a request is about exactly one person.
Source: `Notifications/NotificationScheduler.swift:273-286,340-401,688-723`.

**I38. Weekly digest.** It is sent only while daily reminders are on and the digest is enabled. It is one weekly repeating request `weekly_digest` on the chosen day and time. It is sent only when at least 2 people are due (overdue, due today or due soon, custom-time people included). With one person, the daily reminder already covers them.
Source: `Notifications/NotificationScheduler.swift:238-244,288-305,403-418,466-474`, `UI/ViewModels/SettingsViewModel.swift:144`.

**I39. Master switch, permission and badge.**
- With `notificationsEnabled` off, no reminder or digest requests exist and the badge is 0. Birthdays still schedule.
- Turning any notification toggle on asks for permission if it hasn't been asked yet. If permission isn't granted, the toggle stays off and an Open Settings alert appears.
- Birthday requests are queued only when iOS will actually deliver them.
- The badge counts overdue + due today, plus due soon when that setting is on. It is set directly with `setBadgeCount`.

Source: `Notifications/NotificationScheduler.swift:214,234-257`, `UI/ViewModels/SettingsViewModel.swift:156-198`.

**I40. Birthday notifications.**
- They need the app-wide switch (default off), the person's toggle (default on), and the person not muted. Paused and snoozed people are included unless "ignore snooze/pause" is turned off.
- The birthday comes from the app first, otherwise from Contacts.
- Each fires yearly at the birthday time. Feb 29 is a one-shot trigger re-armed each year: Feb 28 in common years, Feb 29 in leap years.
- Identifiers and threading:
  - one person: `birthday_<uuid>`, category `BIRTHDAY_REMINDER` (has the Log action);
  - several people on the same day: one `birthday_grouped_<month>_<day>` with no category, so no action;
  - both use thread `birthday`.

Source: `Notifications/NotificationScheduler.swift:504-667`.

**I41. Hide names.** When "hide contact names" is on, every reminder, digest and birthday body uses the nameless templates. No person's name appears.
Source: `Notifications/NotificationScheduler.swift:32-58,69-72,384-388,420-427,486-490,619-628,669-674`; asserted in `StayInTouchTests/NotificationSchedulerTests.swift:406-446,700,856`.

**I42. The "Log Connection" action logs in the background.** The person and birthday categories carry one action, `LOG_CONNECTION`, titled "Log Connection", with no options, so it does not open the app.
- It logs a touch now with method Other and applies newest-wins, clearing snooze and custom due date.
- It finishes rescheduling before telling iOS the action is done.
- It does not open the log sheet. [UI-ADJACENT]

Source: `Notifications/NotificationScheduler.swift:108-127`, `App/AppDelegate.swift:52-61`, `App/LogConnectionActionHandler.swift:37-64`.

## App Intents and Shortcuts

**I43. Log Connection intent (`LogTouchIntent`).**
- Parameters:
  - Contact: required
  - Method: default Text
  - Notes: optional, trimmed (blank → nil)
  - Date: optional, defaults to now. A later day is refused and asked for again; a later time today counts as now (#578)
- Runs without opening the app and requires the device to be unlocked.
- Same newest-wins rule as I1.
- Replies "Logged \<phrase\> with \<name\>."
- Errors: "no longer in Keep In Touch" and "Couldn't save".

Source: `AppIntents/LogTouchIntent.swift:13-70`, `AppIntents/IntentActions.swift:42-98`, `AppIntents/TouchMethodAppEnum.swift:31-40`, `AppIntents/IntentError.swift:14-23`.

**I44. Query and open intents.**
- Get Overdue Contacts and Get Due-Soon Contacts return a contact list with no spoken reply, never open the app, and require unlock.
- Both use the shared status logic (`IntentActions.overdueContacts` / `dueSoonContacts` over `PersonStatusService`), non-paused tracked people only, in Home's order. Fixed in #438: Overdue had used a separate database query that ignored custom due dates.
- Open Contact opens the app on that person's detail and returns the "no longer in Keep In Touch" error for a deleted contact.

Source: `AppIntents/GetOverdueContactsIntent.swift:19-42`, `AppIntents/IntentActions.swift` (Queries), `AppIntents/GetDueSoonContactsIntent.swift:16-40`, `AppIntents/OpenPersonIntent.swift:13-50`.

**I45. The Contact entity Siri and Shortcuts see.**
- It exposes only id, display name, nickname and last touch, with no phone or email.
- A deleted contact's id resolves to a placeholder named "(no longer in Keep In Touch)" instead of an empty result.
- Name search uses a parameterised contains match and includes paused people.
- Suggestions are the 12 most recently touched.

Source: `AppIntents/PersonAppEntity.swift:16-116`.

## Widgets

**I46. The home-screen Overdue widget (free).**
- Kind `OverdueWidget`, configurable, small and medium sizes.
- It shows up to 3 at-risk people from tracked, non-paused, non-sample people: overdue first (most days overdue first), then due soon (soonest first).
- Option "Group", default "All groups".
- Option "Show Birthdays", default on, fills free rows with birthdays in the next 7 days.

[CHECK: the "Group" option actually lists Cadences (frequencies), because Core Data `Group` = domain Cadence.]
Source: `KeepInTouchWidget/KeepInTouchWidget.swift:17-64,428-443`, `KeepInTouchWidget/AppIntent.swift:9-22`, `KeepInTouchWidget/GroupAppEntity.swift:17-60`, `Shared/WidgetDataProvider.swift:151-154,213-280,366-379`.

**I47. Lock Screen and Birthday widgets (Pro).**
- `OverdueLockScreenWidget`: circular, rectangular and inline accessory sizes.
- `BirthdayWidget`: small and medium, showing the next birthdays within 7 days.
- Both read Pro status from the App Group cache, treating any failure as free. Free users see a lock placeholder that opens `keepintouch://paywall`.
- The widgets stay listed in the widget gallery, locked rather than hidden.

Source: `KeepInTouchWidget/KeepInTouchWidgetBundle.swift:10-16`, `KeepInTouchWidget/OverdueLockScreenWidget.swift:17-60`, `KeepInTouchWidget/BirthdayWidget.swift:42-78,224-233`, `KeepInTouchWidget/WidgetUpsellView.swift:39,65`.

**I48. How widgets stay current.**
- Each timeline has two entries, now and the next local midnight, each computed as of its own time, and reloads after midnight. "Tomorrow" therefore turns into "today" exactly at midnight.
- The app reloads every widget after each database save or delete, and after any change in Pro status.

Source: `KeepInTouchWidget/KeepInTouchWidget.swift:34-57`, `KeepInTouchWidget/BirthdayWidget.swift:42-47`, `Shared/WidgetDataProvider.swift:298-302`, `Data/CoreData/Repositories/CoreDataRepositoryHelpers.swift:11-15`, `UseCases/PurchaseManager.swift:228-233`.

**I49. Where taps go (widget links and notification taps).**
- URL scheme `keepintouch`:
  - `keepintouch://overdue` → Home tab with filters cleared;
  - `keepintouch://person/<UUID>` → that person's detail;
  - `keepintouch://paywall` → paywall, unless the user is already Pro.
  - Anything else is ignored.
- Widget taps: one person → that person; several at-risk people, or a shared birthday → overview.
- Notification taps read `type`, `personId` and `category`:
  - `person` → detail;
  - `home` → Home with filters cleared.
- Notifications that arrive in the foreground show as banner, sound and badge.

[UI-ADJACENT: tab indices 0-2 are clamped in the router.]
Source: `Shared/DeepLinkRoute.swift:19-58`, `App/DeepLinkRouter.swift:24,34-59`, `UI/Views/MainTabView.swift:155-179`, `Shared/WidgetDataProvider.swift:130-132`, `KeepInTouchWidget/OverdueLockScreenWidget.swift:196-226`, `App/AppDelegate.swift:37-70`, `Info.plist` (`CFBundleURLSchemes`).

## Monetization

**I50. Who has Pro.**
- Pro means any of:
  - grandfathered;
  - owns the one-time purchase `slavins.co.KeepInTouch.pro`;
  - running a TestFlight Beta build.
- Grandfathering is decided once, at the first launch of the paid build: `isGrandfathered = onboardingCompleted` at that moment, and it never changes after.
- The TestFlight grant needs both the `BETA_PRO` build flag (Beta configuration only) and a receipt named `sandboxReceipt`. A Release or App Review build never gets it.

Source: `UseCases/Entitlements.swift:15-21`, `Shared/ProConfig.swift:14`, `UseCases/GrandfatherEvaluator.swift:21-27`, `UseCases/EntitlementBootstrap.swift:29-64`, `Shared/BuildEnvironment.swift:30-52`.

**I51. The free limit is 12 people.**
- The count is tracked people excluding sample data, paused included.
- Every add-from-Contacts path blocks a batch that would cross the limit as a whole (never a partial add) and opens the paywall (`cap_<source>`).
- Onboarding blocks the selection that would cross it, and checks again before continuing.

Source: `Shared/ProConfig.swift:20`, `UseCases/ContactCapGate.swift:16-26`, `UI/Views/Settings/NewContactsPickerView.swift:91-104`, `UI/ViewModels/OnboardingViewModel.swift:344-388`.

**I52. What Pro unlocks.**
- Pro only:
  - committing a bulk log;
  - creating a new cadence;
  - JSON import;
  - Stats & insights;
  - the Paused and Snoozed lists in Settings;
  - setting a snooze, a custom due date or a custom reminder time;
  - pausing someone;
  - the Lock Screen and Birthday widgets;
  - more than 12 people.
- Everything else is free, including export, the home-screen widget, Siri and Shortcuts, editing cadences, groups, birthdays, mute and every notification setting.

Source: `UI/Views/MainTabView.swift:217-221`, `UI/Views/Settings/ManageCadencesView.swift:73-80`, `UI/Views/Settings/DataSettingsView.swift:166-174`, `UI/Views/Settings/SettingsView.swift:195-209,287-295`, `UI/Views/PersonDetail/PersonDetailView.swift:379-396`, I47, I51.

**I53. Losing Pro never traps data.** A free or refunded user always sees the active row for a value that is already set, and can clear or undo it for free: resume, remove snooze, clear due date, restore notification defaults. Only setting a new value is gated, both on the row and again in the action handler. [UI-ADJACENT]
Source: `UI/Views/PersonDetail/PersonSettingsSection.swift:107-149`, `UI/Views/PersonDetail/PersonDetailView.swift:379-396`.

**I54. Buying, restoring and keeping Pro in sync.**
- The paywall always offers the purchase, at the price StoreKit reports, plus Restore Purchases.
- Ask to Buy shows a pending state.
- The purchase manager is the only code that can turn Pro off (refund or revocation). The launch check can only turn it on.
- Pro status is written to `entitlementCache.json` in the App Group, which widgets read.
- The paywall closes once Pro is active.

Source: `UseCases/PurchaseManager.swift:205-302`, `UseCases/EntitlementBootstrap.swift:55-62`, `Shared/EntitlementCache.swift:17-50`, `UI/Views/Paywall/PaywallView.swift:75-78,212-227`.

## Privacy and platform

**I55. Data stays on the device; analytics are off until the person says yes.**
- No cloud sync and no server.
- Data lives in the App Group `group.slavins.co.KeepInTouch`, in `StayInTouch.sqlite`. The store, the entitlement cache and the widget's store all use file protection `completeUntilFirstUserAuthentication`.
- The only network traffic is anonymous TelemetryDeck analytics. The analytics library starts only when analytics is on, which takes a yes in onboarding or in Settings (off by default since #570), and the age signal allows it (#554). Turning it off in Settings stops it, and nothing is sent. A no stays a no: it is also kept outside the database, so neither a failed save nor an old copy of the settings undoes it. After a no, a new yes takes effect at the next launch, which first clears what the library had recorded.

Source: `Shared/AppGroup.swift:12-22`, `Data/CoreData/CoreDataStack.swift:136-141`, `Shared/EntitlementCache.swift:46-50`, `KeepInTouchWidget/WidgetCoreData.swift:38-39`, `UseCases/AnalyticsService.swift:43-80`, `UI/ViewModels/SettingsViewModel.swift:250-255`, `PrivacyInfo.xcprivacy`.

**I56. Privacy screen.** When the app moves to the background, a blur covers the whole active window, including open sheets and full-screen covers, and lifts when it becomes active again. The app-switcher snapshot never shows contact data.
Source: `App/PrivacyOverlayManager.swift:47-114`, `App/AppDelegate.swift:31`.

**I57. Hard accessibility rules.** [UI-ADJACENT]
- Text uses system text styles and scales with Dynamic Type. Fixed sizes are used today only for avatar initials and icons.
- Every control has an accessibility label. VoiceOver hints describe the outcome, not the gesture.
- Status is never shown by color alone: row text, "Paused"/"Snoozed" text, and the Lock Screen ring's filled fraction.
- Status text colors meet WCAG AA through the adaptive design-system colors, never `colorScheme` checks in views.
- Rows carry a "Log connection" VoiceOver action.
- A toast with an action stays up 10 s when VoiceOver is running, instead of 5 s.

Source: `CLAUDE.md` (Accessibility), `UI/DesignSystem.swift:44-49`, `UI/Views/Home/ContactRowStatus.swift:5-7,34-39`, `UI/Views/Home/HomeView.swift:272-278`, `UI/Views/Shared/SuccessToast.swift:36-38`, `Shared/AccessoryWidgetLogic.swift:21-39`, `tasks/lessons.md:25,90,94`.

## Copy that functions as contract

**I58. Siri phrases and intent titles.** Users have learned these phrases; changing them breaks Siri and Spotlight habits.

| Intent | Phrases ("…in Keep In Touch") | Short title |
|---|---|---|
| Log | "Log a connection", "Log connection with \<person\>", "Record a connection" | Log Connection |
| Overdue | "Who's overdue", "Show overdue contacts", "Who needs attention" | Overdue Contacts |
| Due soon | "Who's due soon", "Show due-soon contacts" | Due-Soon Contacts |
| Open | "Open \<person\>", "Show \<person\>" | Open Contact |

Intent titles: "Log Connection", "Get Overdue Contacts", "Get Due-Soon Contacts", "Open Contact".
Source: `AppIntents/KeepInTouchShortcuts.swift:24-64`, `AppIntents/*Intent.swift` titles.

**I59. Identifiers the system and older installs depend on.** Changing any of these orphans pending notifications, placed widgets, saved Shortcuts or the store:
- Notifications:
  - action `LOG_CONNECTION` ("Log Connection");
  - categories `PERSON_REMINDER`, `BIRTHDAY_REMINDER`;
  - request ids `daily_due_today`, `daily_overdue`, `daily_due_soon`, `daily_combined`, `weekly_digest`, `birthday_`, `birthday_grouped_`;
  - userInfo keys `type`, `personId`, `category`;
  - userInfo values `home`, `person`, `daily`, `digest`, `birthday`, `test`, `due_today`, `overdue`, `due_soon`.
- Widget kinds `OverdueWidget`, `OverdueLockScreenWidget`, `BirthdayWidget`, and the "All groups" id `00000000-0000-0000-0000-000000000000`.
- URL scheme `keepintouch`.
- Background task `com.slavins.keepintouch.refresh`.
- App Group, store file name and Pro product id.

Source: `Notifications/NotificationScheduler.swift:108-127,688-755`, `KeepInTouchWidget/*Widget.swift` (`kind`), `KeepInTouchWidget/GroupAppEntity.swift:17`, `App/AppDelegate.swift:104-106`, `Shared/AppGroup.swift:12-18`, `Shared/ProConfig.swift:14`.

**I60. Strings pinned by tests or saved into data.**
- Siri replies (`loggedPhrase`): "a text", "a call", "time in person", "an email", "a FaceTime call", "a connection" (unit-tested).
- The placeholder name "(no longer in Keep In Touch)".
- The intent error messages.
- "Resumed tracking", which is written into `TouchEvent.notes`.
- Export JSON keys and `version: 3`, plus the CSV headers. Old backups must keep importing.
- The UI launch test passes on the "Keep In Touch" title or the "Get started" button (sentence case since #449). Renaming both breaks the test.

Source: `StayInTouchTests/AppIntents/IntentCopyAndPolicyTests.swift:15-25`, `AppIntents/PersonAppEntity.swift:78`, `AppIntents/IntentError.swift:14-23`, `UI/ViewModels/PersonDetailViewModel.swift:306,317`, `UseCases/ExportModels.swift:127-176`, `UseCases/DataExportService.swift:35,73,112`, `StayInTouchUITests/StayInTouchUITests.swift:31-39`, `UI/Views/Home/HomeView.swift:34`, `UI/Views/Onboarding/WelcomeView.swift:31`.

---

## PRD vs code disagreements

The code wins in each case. PRD = `FINAL-PRD.md`.

- **Not in the PRD at all.** Freemium (12-person cap, Pro purchase, grandfathering), App Intents and Siri, all three widgets, Stats, CSV export and JSON import, custom due date, snooze, birthdays and birthday notifications, FaceTime and WhatsApp/Signal quick actions, bulk log, time of day, nicknames, fresh start. The PRD lists Shortcuts, widgets and analytics as V2 (§8.1, §8.2).
- **TouchMethod.** The PRD has 5 methods (§1.4); the code has 6, adding FaceTime, and shows "IRL" as "In person".
- **Log date.** The PRD logs with the current date only (§2.4). The code allows any past date plus a time of day.
- **Removing someone.** The PRD soft-deletes with `isTracked` (§1.1). The code hard-deletes with an Undo toast and never sets `isTracked` to false.
- **Default cadences.** The PRD says `isDefault` means "cannot be deleted" (§1.2, AC-403). The code also uses it as the single "default" marker: "Make default" clears the others.
- **People with nothing logged.** The PRD says "unknown" status, hidden from Home (§5.6, AC-304). The code schedules them from `cadenceAddedAt` (staggered on import), so they stay in a bucket.
- **Due-soon window.** The PRD uses `dueSoonWindowDays` for Home (§1.5, §6.1). The code uses each cadence's `warningDays`; the setting is unused.
- **Theme.** The PRD has dark/light, default Dark (§1.5, §6.1). The code has system/light/dark, default System.
- **Digest default.** The PRD defaults the digest on (§6.1); the code defaults it off.
- **Reminders.** The PRD (§4.1) describes one non-repeating notification per breach, tracked with `lastBreachNotificationAt`, and thread `breach-YYYYMMDD`. The code rebuilds repeating daily requests with three grouping modes, and that field doesn't exist.
- **Digest content.** The PRD (§4.2) has "Weekly check-in reminder" listing the 5 most overdue as "+Nd". The code titles it "Your week in touch", includes due-soon people, needs 2 or more people, and names the first 3.
- **Per-person reminder settings.** The PRD (§4.3) says they are not in the V1 UI. The code exposes mute (free) and a custom time (Pro).
- **Background task.** The PRD has `com.app.refreshSLA` daily at 00:00 (§4.5). The code has `com.slavins.keepintouch.refresh`, earliest 6 h later, rebuilding everything.
- **Deleted contacts.** The PRD shows a banner with Keep as Manual / Delete and clears `cnIdentifier` (§5.1, §5.8, AC-802). The code sets `contactUnavailable`, disables quick actions, keeps the identifier and offers Relink.
- **Contacts sync.** The PRD has a manual "Sync from Contacts" in Settings (§6.4). The code syncs automatically when Contacts change, plus pull-to-refresh.
- **Sample data.** The PRD's demo mode replaces real data with a `demo-` id prefix (§6.2, AC-703/704). The code shows sample people alongside real data, flagged `isDemoData`.
- **Export format.** The PRD has a `contacts`/`history` schema named `stay-in-touch-export-…` (§6.3). The code writes `version: 3` with cadences, groups and people, as `keepintouch-export-….json`, plus CSV.
- **Home.** The PRD has collapsible sections, a Sort control, red/orange/green dots and no swipe actions (§2.2, §3.1, AC-105). The code has native List sections that don't collapse, frequency and group filters, no sort, text status, and a leading swipe to log.
- **Pause.** The PRD asks for a first-time pause confirmation (§3.2). The code has none, but asks "When did you last connect?" on resume.
- **Search.** The PRD searches display name only (§2.2). The code's Home search also matches nickname and group name.
- **CLAUDE.md vs code.** CLAUDE.md says the current model is v10 and its AppSettings list lacks `isGrandfathered` and `proStatusEvaluated`. The code is on v11.

## Things that look like invariants but are open

The redesign may change these freely, as long as the numbered invariants above still hold:

- Section names ("Reach out", "Coming up", "Later"), the Home summary line wording, and the caught-up wording. I27 limits only what they may claim.
- The tab structure (Home, Contacts, Settings), whether Person detail is a sheet or a pushed screen, and where Settings rows live. If tabs change, update `DeepLinkRouter.validTabs` and the deep-link handling (I49).
- Notification titles and body templates, and the emoji in birthday titles. The no-names rule (I41) and the identifiers (I59) stay.
- Toast and banner styling, and the 5 s undo duration. Undo has to exist (I4, I17) and stay reachable under VoiceOver (I57).
- Paywall layout and marketing copy. Purchase, Restore and the StoreKit price stay (I54).
- Widget layouts, colors, upsell wording, avatars and the empty-state wording within I27.
- Onboarding screens, their order, illustrations and copy, provided the outcome in I22 holds and the launch test strings in I60 are updated.
- The tour, tips, What's New, haptic style, motion and transitions. "Success feedback only after the write" (I2) stays.
- Status colors (subject to WCAG AA), the accent color, SF Symbols, the app icon and avatar colors.
- Filter presentation (toolbar menu vs chips), the search prompt text, and the A-Z index styling.
- Display names of methods, themes and grouping modes. The stored spellings (I29) stay.
- Default method choices (Text for a single log, IRL for bulk) and the snooze presets (3/7/14 days) are product choices, not data contracts. They are listed in I2 and I11 because changing them changes what gets logged; dropping them from those invariants is your call.
