# Screen and state inventory (Round 2, phase C)

Date: 2026-12-15. Source: production code identical to `feature/design-audit`. DesignLab excluded.
Paths are relative to `StayInTouch/StayInTouch/` unless they start with `KeepInTouchWidget/`. Line numbers come from grep and reads on this date; re-grep before relying on one after edits.
Preview column: only 3 app previews and 7 widget previews exist (ContentView:78, AllCaughtUpView:20, OnboardingFlowView:98; widget files listed in W). Everything else is "no".
Fixture shorthand: `demo` = Demo mode data; `empty` = fresh store; `free12` = free user near cap (ProConfig.freeContactLimit); `pro`/`free` = PurchaseManager.isPro; `UITest` = `-uiTesting` in-memory store.

Dynamic Type switches found in code (all repeated in the tables below):
- ContactCard: stacked, avatar dropped, no line limits at size >= .xxLarge (UI/Views/Home/ContactCard.swift:34, 45); ViewThatFits name+due on one line vs two (:64).
- TimelineEntryView: ViewThatFits (UI/Views/PersonDetail/TimelineEntryView.swift:41).
- PersonQuickActionsBar: three actions row vs stacked at isAccessibilitySize (:19), icon+label HStack vs VStack (:163).
- OnboardingChoiceList AdaptiveChoiceRow: label/control HStack vs VStack at isAccessibilitySize (:76).
- PaywallView: layout and hero change at isAccessibilitySize (:45, :56).
- Nothing else in UI/ checks Dynamic Type; DesignSystem has no switch.

## Home and logging (H)

| id | screen or surface | state | how to reach | drawing file:line | preview | fixture needed |
|---|---|---|---|---|---|---|
| H1 | Launch gate (ContentView) | loading: bare ProgressView while settings load | cold launch | UI/Views/ContentView.swift:20 | yes (:78, shows whichever state resolves) | none; slow store hard to force |
| H2 | Home | empty, no people: "No people yet" + Add from Contacts | fresh install, skip picker | UI/Views/Home/HomeView.swift:288 | no | empty |
| H3 | Home | empty, Add from Contacts busy (ProgressView in button) | tap Add from Contacts | HomeView.swift:304-310 | no | empty + contacts granted |
| H4 | Home | empty, search with no results (ContentUnavailableView.search) | type nonsense in search | HomeView.swift:284 | no | demo |
| H5 | Home | empty, filter with no results ("No matches" + Clear filters) | pick a cadence/group with no people | HomeView.swift:286-295 | no | demo + empty group |
| H6 | Home | typical: summary headline + Reach out / Coming up / Later sections | normal use | HomeView.swift:130-190 | no | demo |
| H7 | Home | summary line variants (headline with/without detail), hidden while searching, filtering, or select mode | open Home; search | HomeView.swift:~228 summaryView; ViewModels/HomeViewModel.swift summary | no | demo with/without upcoming dues |
| H8 | Home | All caught up banner (tracked, none overdue/due soon, at least one logged touch, no filter) | log everyone | UI/Views/Home/AllCaughtUpView.swift:5 ; shown HomeView.swift:~165 | yes (AllCaughtUpView:20) | demo all logged |
| H9 | Home | all people present but none ever logged: banner suppressed, no overdue (#395) | import then do nothing | HomeViewModel.swift:43 | no | people with lastTouchAt nil |
| H10 | Home | TipView "Log a catch-up" (rules: walkthrough done, Home appeared twice) | open Home twice after tour | HomeView.swift:150; UI/Views/Tutorial/Tips/LogCatchUpTip.swift:30 | no | tip datastore reset |
| H11 | Home filter menu | no filter / frequency filter / group filter / both (filled symbol when active) | toolbar menu | HomeView.swift:~337 filterMenu; isFilterActive HomeViewModel.swift:51 | no | demo with groups |
| H12 | Home | pull to refresh from Contacts (isRefreshing) | pull down | HomeView.swift:~192 refreshable; HomeViewModel isRefreshing | no | contacts granted |
| H13 | Home select mode | select mode with RECENT groups chips, selection count, SelectionActionBar | tap Select | HomeView.swift:~100; UI/Views/Bulk/RecentGroupsSection.swift:22; UI/Views/Shared/SelectionActionBar.swift:48 | no | demo + recent groups store |
| H14 | Home select mode | zero selected: commit label without count; Select disabled when no people | Select with none | SelectionActionBar.swift:49; HomeView.swift:~326 | no | demo / empty |
| H15 | Home row (ContactCard) | overdue: "Overdue by N days", attention color | demo overdue person | UI/Views/Home/ContactCard.swift:45-80; ContactRowStatus.swift:36 | no | person overdue |
| H16 | Home row | due soon: "Due tomorrow" / "Due in N days", attention color | demo | ContactRowStatus.swift:36-45 | no | person due soon |
| H17 | Home row | due today, on track ("Due in N days", plain), no due date resolved (dueText nil) | demo | ContactRowStatus.swift:55-60 | no | person with no cadence due date |
| H18 | Home row | paused ("Paused" replaces due text, no color) | pause a contact (Pro) | ContactRowStatus.swift:32 | no | paused person |
| H19 | Home row | snoozed ("Snoozed") | snooze a contact (Pro) | ContactRowStatus.swift:35 | no | snoozed person |
| H20 | Home row | birthday today: gift glyph after name | demo person with today's birthday | ContactCard.swift:~100 nameLine | no | birthday = today |
| H21 | Home row | never logged ("Not logged yet") | imported without seeding | ContactRowStatus.swift:84 | no | lastTouchAt nil |
| H22 | Home row | long name + nickname + several group names (secondaryText wraps to 2 lines, ellipsis) | longest real data | ContactCard.swift:~108-123 | no | long displayName, nickname, 3+ groups |
| H23 | Home row | Dynamic Type under xxLarge: avatar + ViewThatFits one-line vs two-line | text size change | ContactCard.swift:64 | no | any row + long name |
| H24 | Home row | Dynamic Type >= xxLarge: stacked, no avatar, unlimited lines | text size change | ContactCard.swift:34, 45 | no | any row + long name |
| H25 | Home row | select mode: leading check circle on/off | Select | ContactCard.swift:~40 | no | demo |
| H26 | Home row | swipe action Log; context menu Log / Open / Log connection | swipe or long-press | HomeView.swift:~255-285 | no | demo |
| H27 | LogTouchModal sheet (from row swipe) | typical form (method picker, date, time of day, notes) | swipe Log | UI/Views/PersonDetail/LogTouchModal.swift; TouchEditorForm.swift; TouchMethodPicker.swift | no | demo person |
| H28 | LogTouchModal | alert "Couldn't save" ("Your notes are still here") | save failure | LogTouchModal.swift:53 | no | injected repo failure |
| H29 | TouchMethodPicker | primary tiles plus More sheet (FaceTime / Email / Other) with selected secondary shown on tile | tap More | TouchMethodPicker.swift:34-64, 119-150 | no | none |
| H30 | TouchEditorForm | notes at character limit (input refused/trimmed) | paste long notes | TouchEditorForm.swift:37 | no | 1000+ char paste |
| H31 | BulkLogTouchModal sheet | new batch (free: paywall instead, source bulk_log) | Select, pick people, Log Connection | UI/Views/Bulk/BulkLogTouchModal.swift; MainTabView.swift:93, 198-200 | no | demo, pro |
| H32 | BulkLogTouchModal | batch edit from "Forgot someone?" toast (subtitle, Save changes, prior selection restored) | tap toast action | MainTabView.swift:~205, 347; SelectionActionBar.swift:71 | no | prior batch |
| H33 | BulkLogTouchModal | alert "Couldn't save" ("Your selection is still here") | save failure | BulkLogTouchModal.swift:111 | no | injected failure |
| H34 | Success toast (SuccessToast) | message only; message + action (Undo / Forgot someone?); with skipped count suffix | after log, bulk log, removal | UI/Views/Shared/SuccessToast.swift:88; HomeView.swift:392; MainTabView.swift:366 | no | none |
| H35 | Success toast | VoiceOver on and has action: 10 s instead of 5 s | VoiceOver | SuccessToast.swift:~38 | no | VoiceOver |
| H36 | Error toast | message, from viewmodel failures, onboarding save failed, undo-remove failed | forced failure | Utilities/Views/ErrorToast.swift:12-84; ViewModels/ViewModelErrorHandling.swift:48-73 | no | injected failure |
| H37 | FreshStartPromptView (full screen cover) | reason inactive / overwhelmed / both: three title+body variants | open after long absence or many overdue | UI/Views/Home/FreshStartPromptView.swift:23-90; MainTabView.swift:118 | no | settings last open date, overdue count |
| H38 | FreshStart confirmationDialog "Start Fresh?" | confirm / cancel, destructive Reset the Clock | tap Start Fresh | FreshStartPromptView.swift:60 | no | same as H37 |
| H39 | Tab bar / MainTabView | three tabs with filled/outline symbols; select-mode action bar overlay | launch | UI/Views/MainTabView.swift:23-53 | no | demo |
| H40 | Privacy overlay | blur window on resign active (App/PrivacyOverlayManager.swift:19) | background the app | App/PrivacyOverlayManager.swift | no | none |
| H41 | Contact access alerts (shared) | "No New Contacts", "Limited Contact Access", "Contacts Access Required" | Add from Contacts with granted / limited / denied | UI/Views/Shared/ContactAccessAlerts.swift:29, 34, 40 | no | contacts granted / limited / denied |
| H42 | NewContactsPickerView sheet (from Home banner/refresh) | list of new contacts with search; free cap notice and paywall hook; Import disabled when none selected | Add from Contacts with new contacts | UI/Views/Settings/NewContactsPickerView.swift:28-110; HomeView.swift:62 | no | free12 + 5 new contacts |
| H43 | Paywall sheet from MainTabView | widget deep link (source widget), bulk_log | widget tap as free user | MainTabView.swift:96, 177, 219 | no | free |

## Person detail and its sheets (P)

| id | screen or surface | state | how to reach | drawing file:line | preview | fixture needed |
|---|---|---|---|---|---|---|
| P1 | PersonDetail (sheet from MainTabView) | typical: hero, quick actions, notes card, history, Log Connection bottom bar | tap a row | UI/Views/PersonDetail/PersonDetailView.swift:78-135; MainTabView.swift:81 | no | demo person with 5+ events |
| P2 | PersonHeroSection | overdue: "Overdue by N days" (isOverdue) | overdue person | PersonHeroSection.swift:~190-225 statusLines | no | overdue |
| P3 | PersonHeroSection | due today; next due date shown; no cadence -> nextDue nil; year added when not this year | various | PersonHeroSection.swift:~205-250 | no | cadence variants |
| P4 | PersonHeroSection | paused: "Paused" + pausedBanner with Resume | paused person | PersonHeroSection.swift:25, 149-170 | no | paused |
| P5 | PersonHeroSection | snoozed: "Snoozed until <date>" | snoozed person | PersonHeroSection.swift:~202 | no | snoozed |
| P6 | PersonHeroSection | contact unavailable: banner, Link to Contact, Remove; quick actions dimmed to 0.4 and disabled | person whose cnIdentifier was deleted | PersonHeroSection.swift:21, 95-140; PersonDetailView.swift:~92 | no | contactUnavailable = true |
| P7 | PersonHeroSection | never logged ("Not logged yet") | new person | PersonHeroSection.swift:~192 | no | lastTouchAt nil |
| P8 | PersonHeroSection | birthday set (button), birthday today (no distinct draw in hero; verify), none | birthday data | PersonHeroSection.swift:~60 | no | birthday today |
| P9 | PersonHeroSection | nickname line, cadence name, up to 3 group pills + "+N" | longest real data | PersonHeroSection.swift:~35-90 | no | long name, nickname, 5 groups |
| P10 | PersonHeroSection | photo vs initials fallback (ContactPhotoView) | with and without Contacts photo | UI/Views/Components/ContactPhotoView.swift:19-24 | no | with/without photo; contacts denied |
| P11 | PersonQuickActionsBar | Call / Message / Email enabled; each disabled without number or email ("unavailable") | person without phone/email | PersonQuickActionsBar.swift:60-130 | no | person no phone, no email |
| P12 | PersonQuickActionsBar | Call menu: Phone / FaceTime; Message menu with preferred messenger and dot badge | tap Call, Message | PersonQuickActionsBar.swift:~85-135 | no | multiple messengers installed |
| P13 | PersonQuickActionsBar | quickActionMessage text ("Couldn't log that connection.") | log failure | PersonQuickActionsBar.swift:~35; PersonDetailView.swift:551 | no | injected failure |
| P14 | PersonQuickActionsBar | accessibility size: actions stacked vertically, icon beside label | Dynamic Type AX | PersonQuickActionsBar.swift:19, 163 | no | any person |
| P15 | PersonDetailView | quick-action undo banner at top ("Logged call. Didn't connect?" + Undo, 5 s) | tap Call then return | PersonDetailView.swift:194, 556-600 | no | person with phone |
| P16 | PersonDetailView | phone chooser dialog "Choose a number"; email chooser "Choose an email" | person with multiple | PersonDetailView.swift:168, 184 | no | multiple numbers/emails |
| P17 | PersonConversationContextCard | empty notes (prompt "What to talk about") / filled / at character limit | notes field | PersonConversationContextCard.swift:48-96 | no | long notes |
| P18 | PersonTouchHistorySection | empty: "No connections yet" | new person | PersonTouchHistorySection.swift:~32 | no | no events |
| P19 | PersonTouchHistorySection | 1-3 events; more than 3 shows See All / Hide | many events | PersonTouchHistorySection.swift:~22-60 | no | 10 events |
| P20 | TimelineEntryView | method + time of day + date on one line vs two (ViewThatFits); notes; last row without connector | long notes, large text | TimelineEntryView.swift:28-72 | no | event with notes, long method text |
| P21 | Timeline row menu | Edit / Delete | long-press or button | PersonTouchHistorySection.swift:~48-58 | no | event |
| P22 | EditTouchModal sheet | edit form with date label, Save/Cancel, Delete button | tap Edit on event | UI/Views/PersonDetail/EditTouchModal.swift:34-81 | no | event |
| P23 | EditTouchModal alert | "Delete connection?" ("This can't be undone.") | tap Delete | EditTouchModal.swift:73 | no | event |
| P24 | PersonDetail alerts | Resume tracking? (Today / Pick Date / Skip / Cancel), Delete connection?, Remove contact?, Couldn't remove contact | various | PersonDetailModal.swift:40-100; PersonDetailView.swift:~340-365 | no | paused; event; person |
| P25 | Toolbar | Edit button opens Contact Settings; menu has Remove from Keep In Touch; hidden in preview mode | toolbar | PersonDetailView.swift:228-250 | no | none |
| P26 | Contact Settings sheet (PersonSettingsSection) | collapsed/expanded rows: Frequency, Reminder date, Snooze, Birthday, Birthday notifications toggle, Groups, Custom notification time, Mute, Pause, Remove | Edit | PersonDetailView.swift:159, 268-300; PersonSettingsSection.swift:38-382 | no | demo |
| P27 | Contact Settings | free user: Reminder date, Custom time, Snooze, Pause rows show lock + paywall; active setting still shown for ex-Pro | free user | PersonSettingsSection.swift:107-150, 405-424 | no | free; free with existing snooze |
| P28 | Contact Settings | snooze set ("Until <date>", Clear) vs "Not snoozed" | snoozed person | PersonSettingsSection.swift:205-225 | no | snoozed |
| P29 | Contact Settings | custom due date set vs "Not set" | person with customDueDate | PersonSettingsSection.swift:173-190 | no | customDueDate |
| P30 | Contact Settings | birthday "from Contacts" caption when only the Contacts birthday exists | person with contact birthday | PersonSettingsSection.swift:249 | no | contactBirthday set |
| P31 | Contact Settings | groups preview "+N" and Manage; custom notification time row with value/"Not set" | many groups | PersonSettingsSection.swift:282-345 | no | 4 groups |
| P32 | Contact Settings | mute notifications on, birthday notifications toggle on/off | toggles | PersonSettingsSection.swift:266, 351 | no | none |
| P33 | CadencePickerSheet | selected check, labels | Frequency row | UI/Views/PersonDetail/CadencePickerSheet.swift:10-40 | no | 3+ cadences |
| P34 | GroupManagerSheet | no groups (empty list; check own empty copy) and selected checks | Groups Manage | UI/Views/PersonDetail/GroupManagerSheet.swift:21-43 | no | zero groups; groups |
| P35 | BirthdayEditorSheet | new / existing with Remove Birthday; day clamps to month length | Birthday row | UI/Views/PersonDetail/BirthdayEditorSheet.swift:32-70 | no | birthday nil / set |
| P36 | datePickerSheet | Last Connection, Reminder Time (wheel), Snooze Until, Due Date | Settings rows, resume prompt | PersonDetailView.swift:~323-336 | no | none |
| P37 | Paywall sheet from person detail | sources: custom_notification_time, pause, snooze, custom_due | free user taps locked row | PersonDetailView.swift:337, 391-392 | no | free |
| P38 | PersonDetail preview mode (walkthrough) | settings expanded inline; toolbar hidden; quick actions inert | tour | PersonDetailView.swift:62-70, 130-135; Tutorial/TutorialPersonDetailHost.swift | no | TutorialDemoData.swift |
| P39 | Remove undo | Success toast "Removed <name>" + Undo; restore failure error toast | confirm Remove | PersonDetailView.swift:614-619 | no | person |
| P40 | Relink contact picker | system CNContactPickerViewController | Link to Contact | UI/Views/Components/SingleContactPickerView.swift:15-55 | no | contacts permission |

## Onboarding (O)

| id | screen or surface | state | how to reach | drawing file:line | preview | fixture needed |
|---|---|---|---|---|---|---|
| O1 | OnboardingFlowView chrome | progress bar (hidden on welcome), back button, step transitions | first launch | UI/Views/Onboarding/OnboardingFlowView.swift:57-90 | yes (:98) | empty, UITest |
| O2 | WelcomeView | typical | first launch | UI/Views/Onboarding/WelcomeView.swift:16-31 | via flow preview | empty |
| O3 | ContactsPermissionView | pre-prompt before system alert | Get Started | ContactsPermissionView.swift:17-23 | via flow | empty |
| O4 | ContactsRequiredView | skipped or not yet asked: "Allow Access" | decline prompt | ContactsRequiredView.swift:20-45 | no | contacts not determined |
| O5 | ContactsRequiredView | denied: "Open Settings" text variant; re-reads status on return to active | deny in system | ContactsRequiredView.swift:25-34, 50-60 | no | contacts denied |
| O6 | ContactsRequiredView | secondary: Try with sample data, Continue without contacts | same | ContactsRequiredView.swift:38-44 | no | contacts denied |
| O7 | ContactPickerView | loading contacts (check isLoading handling) | after granting | ContactPickerView.swift:65-100 | no | large address book |
| O8 | ContactPickerView | empty address book ("There is no one in Contacts yet") | no contacts | ContactPickerView.swift:77-82 | no | empty address book |
| O9 | ContactPickerView | limited access, nothing shared: showsLimitedEmptyState | iOS 18 limited, empty | ContactPickerView.swift:65-76 | no | limited, 0 contacts |
| O10 | ContactPickerView | limited access with contacts: "Add more people" toolbar button; system access picker | limited | ContactPickerView.swift:28-33, 218-226 | no | limited, some contacts |
| O11 | ContactPickerView | typical: A-Z sections, search, selection count bottom bar | full access | ContactPickerView.swift:85-200 | no | 100+ contacts |
| O12 | ContactPickerView | search no results (search(text:)) | type nonsense | ContactPickerView.swift:126-128 | no | contacts |
| O13 | ContactPickerView | free user selecting cap: counter "N of 12 free", cap notice and paywall link | select past cap | ContactPickerView.swift:131-135, 189-203; ViewModels/OnboardingViewModel.swift capMessage | no | free, 13+ contacts |
| O14 | ContactPickerView | Pro (or Beta grant): counter "N selected" | pro | ContactPickerView.swift:189 | no | pro |
| O15 | Paywall sheet from onboarding | source cap_onboarding | tap cap notice | ContactPickerView.swift:53 | no | free |
| O16 | CadenceAssignmentView | per person frequency choice rows (menu); AX size stacks label over control | after picker | UI/Views/Onboarding/CadenceAssignmentView.swift:20; OnboardingChoiceList.swift:73-90 | no | 12+ picked, long names |
| O17 | LastTouchSeedingView | per person "when did you last talk" rows | after cadence | LastTouchSeedingView.swift:19; OnboardingChoiceList.swift | no | picked people |
| O18 | NotificationsPermissionView | typical with Continue; finish arrow becomes check (celebratesFinish) | last step | NotificationsPermissionView.swift:19-62 | no | none |
| O19 | NotificationsPermissionView | notifications denied in system prompt: flow completes, nothing drawn differently (verify) | deny | NotificationsPermissionView.swift:24 | no | notifications denied |
| O20 | Onboarding importing/completing | importing and completing disable back; progress at 1.0 | tap Continue on last step | ViewModels/OnboardingViewModel.swift:42-52 | no | large pick |
| O21 | Onboarding save failure | error toast .saveFailed("Onboarding") | forced failure | OnboardingViewModel.swift:415 | no | injected failure |
| O22 | OnboardingStepLayout | scroll, readable column width 420, hero hidden from VoiceOver | any step, iPad, AX size | OnboardingStepLayout.swift:15-60 | no | none |
| O23 | Sample data path | "Try with sample data" lands on Home with demo rows | Contacts denied | ContactsRequiredView.swift:38 | no | demo |
| O24 | Without-contacts path | Home empty state (H2) | Continue without contacts | ContactsRequiredView.swift:43 | no | empty |

## Paywall (W-less prefix: PW)

| id | screen or surface | state | how to reach | drawing file:line | preview | fixture needed |
|---|---|---|---|---|---|---|
| PW1 | PaywallView | loading price (disabled button with spinner, "Loading price") | open paywall | UI/Views/Paywall/PaywallView.swift:148-156 (offset: priceControl ~127-180) | no | StoreKit config, slow |
| PW2 | PaywallView | loaded: "Unlock Pro for <price>" | open paywall | PaywallView.swift:158-176 | no | StoreKit config |
| PW3 | PaywallView | product load failed: "Couldn't reach the App Store." + Try Again | offline | PaywallView.swift:129-146 | no | StoreKit failure |
| PW4 | PaywallView | purchasing (spinner), unlocking ("Unlocking Pro..."), pending ("Waiting for approval"), restoring (spinner) | tap buy or Restore | PaywallView.swift:163-166, 194-197; UseCases/PurchaseManager.swift:258-297 | no | StoreKit test session |
| PW5 | PaywallView | statusMessage variants: purchase went through but not unlocked; waiting for approval; couldn't be completed; no previous purchase found | purchase flows | PaywallView.swift:105-106; PurchaseManager.swift:258, 263, 269, 293 | no | StoreKit test session |
| PW6 | PaywallView | isPro becomes true: auto-dismiss with success haptic | purchase or restore | PaywallView.swift:54-57 | no | pro flip |
| PW7 | PaywallView | accessibility size: layout changes; some blocks hidden | Dynamic Type AX | PaywallView.swift:24-35 (+22 offset: 45, 56 per grep) | no | any |
| PW8 | PaywallView | close button: .close role on iOS 26+, xmark Label before | open | PaywallView.swift:211-216 | no | iOS 17-25 vs 26 |
| PW9 | PaywallView | copy blocks: headline, feature list, "No ads, no account", one-time purchase, Restore | open | PaywallView.swift:65-120 | no | none |
| PW10 | Paywall presenters | sources: settings_upgrade, stats, paused_contacts, snoozed_contacts, custom_cadence, import, cap_onboarding, cap_home, cap_settings, bulk_log, widget, custom_notification_time, pause, snooze, custom_due | each gate | MainTabView.swift:97; SettingsView.swift:120, 176; NewContactsPickerView.swift:100, 110; ManageCadencesView.swift:78, 109; DataSettingsView.swift:116, 171; ContactPickerView.swift:54; PersonDetailView.swift:337 | no | free |
| PW11 | Pro vs free Beta | Beta archive grants Pro (BETA_PRO) so paywall never shows in TestFlight Beta | Beta scheme | Utilities BuildEnvironment.grantsProForTesting | no | Release build |

## Settings and its screens (S)

| id | screen or surface | state | how to reach | drawing file:line | preview | fixture needed |
|---|---|---|---|---|---|---|
| S1 | SettingsView | typical: People, general group, Help, Pro, About sections | Settings tab | UI/Views/Settings/SettingsView.swift:106-140 | no | demo |
| S2 | People section | free: Frequencies/Groups rows; custom items locked; Pro: Paused, Snoozed rows | free vs pro | SettingsView.swift:181-215, 287-300 | no | free, pro |
| S3 | People section | Last sync line; "Checking contacts..." while syncing | after sync | SettingsView.swift:216-230 | no | lastContactsSyncAt set |
| S4 | People section | Add from Contacts outcomes: picker / no new / limited alert / denied alert | tap row | SettingsView.swift:249-262; Shared/ContactAccessAlerts.swift | no | contacts granted / limited / denied |
| S5 | People section | Start Fresh confirmationDialog ("Everyone starts fresh from today...") | Reset clock row | SettingsView.swift:~235-247 | no | none |
| S6 | Settings sheet | contact import steps: pickingContacts, cadence assignment, last-touch seeding (sheet item) | Add from Contacts | SettingsView.swift:53-64; Settings/SettingsCadenceAssignmentView.swift:21; SettingsLastTouchSeedingView.swift:18 | no | new contacts |
| S7 | Import success banner | "Imported N contact(s)" with Dismiss, 5 s | after import | SettingsView.swift:411-436 | no | import 1 and many |
| S8 | General group | Appearance picker (system, light, dark), Notifications link, Stats locked/unlocked, Data & Privacy | open | SettingsView.swift:~270-300 | no | free, pro |
| S9 | Help section | Replay tutorial, demo mode toggle, DEBUG send test notification (absent in Release) | open | SettingsView.swift:305-346 | no | demo on/off |
| S10 | Alert "Reset Feature Tips?" | confirm; then error toast "Feature tips will reset the next time you open..." | Help row | SettingsView.swift:47; SettingsViewModel.swift:286 | no | none |
| S11 | Pro section | free: row with price trailing (price may be nil while loading); pro: value row, not tappable | open | SettingsView.swift:352-370 | no | free with/without product, pro |
| S12 | About section | version label from GeneratedVersion, support mailto, privacy URL | open | SettingsView.swift:387-410 | no | none |
| S13 | NotificationSettingsView | typical: Connection Reminders, Weekly Digest, Birthday Reminders, Privacy | Settings > Notifications | UI/Views/Settings/NotificationSettingsView.swift:68-250 | no | notifications authorized |
| S14 | NotificationSettingsView | notifications denied in iOS: systemDeniedSection + Open Settings; toggles use effective values | deny in iOS | NotificationSettingsView.swift:50-66 | no | notifications denied |
| S15 | NotificationSettingsView | alert "Notifications Disabled" when toggling on while denied | toggle on | NotificationSettingsView.swift:64 | no | denied |
| S16 | NotificationSettingsView | daily off: reminder time and grouping hidden; digest toggle footer "Turn on Daily Reminders" | toggle off | NotificationSettingsView.swift:80-110, 164-166 | no | daily off |
| S17 | NotificationSettingsView | sheets: breach time, digest time, birthday time (wheel), digest day list | tap rows | NotificationSettingsView.swift:40-61, 224-275 | no | none |
| S18 | NotificationSettingsView | birthday on: time and "Include Snoozed & Paused" shown | birthday toggle | NotificationSettingsView.swift:182-205 | no | birthday on |
| S19 | NotificationSettingsView | grouping picker (per type, per day, per person), badge Due Soon toggle, hide names toggle | pickers | NotificationSettingsView.swift:97-113, 213 | no | none |
| S20 | DataSettingsView | typical: backup note, Export, Import, analytics toggle | Settings > Data | UI/Views/Settings/DataSettingsView.swift:129-201 | no | demo |
| S21 | DataSettingsView | Export format confirmationDialog; share sheet | tap Export | DataSettingsView.swift:37, 153 | no | people |
| S22 | DataSettingsView | importing: "Importing..." spinner | choose file | DataSettingsView.swift:177-182 | no | export file |
| S23 | DataSettingsView | import free: paywall (source import); alerts Import Complete / Import Failed | import | DataSettingsView.swift:105-116, 171 | no | free; bad file |
| S24 | ImportPreviewView sheet | new / updated / ambiguous sections, summary labels, Nothing to import, skipped entries | pick file | UI/Views/Settings/ImportPreviewView.swift:37-145 | no | export file variants |
| S25 | PostImportMatchView sheet | linked vs unmatched contacts; "No contacts to link"; all linked (green) | after import | UI/Views/Settings/PostImportMatchView.swift:35-105 | no | import with cnIdentifiers |
| S26 | ManageCadencesView | list with Default tag, counts, swipe Edit/Delete (default cannot delete) | Frequencies | UI/Views/Settings/ManageCadencesView.swift:30-65 | no | cadences |
| S27 | ManageCadencesView | + button: pro opens editor; free opens paywall | toolbar | ManageCadencesView.swift:72-80 | no | free, pro |
| S28 | ManageCadencesView | alerts: Cannot Delete; Delete Frequency? (moves N contacts) | swipe | ManageCadencesView.swift:111-132 | no | cadence with contacts |
| S29 | CadenceEditorSheet | new / edit, steppers (days, warning), Set as default, Save disabled when invalid (blank or over 50 chars) | + or Edit | UI/Views/Settings/CadenceEditorSheet.swift:22-107 | no | none |
| S30 | CadenceContactsView | empty "No contacts in this frequency"; list with remove (default has no target) | tap cadence | UI/Views/Settings/CadenceContactsView.swift:24-70 | no | empty cadence |
| S31 | ManageGroupsView | list with counts, swipe Edit/Delete; Delete Group? alert | Groups | UI/Views/Settings/ManageGroupsView.swift:27-98 | no | groups; zero groups |
| S32 | GroupEditorSheet | new / edit, color, Save disabled when invalid | + or Edit | UI/Views/Settings/GroupEditorSheet.swift:54-62 | no | none |
| S33 | GroupContactsView | empty "No contacts yet"; list with remove | tap group | UI/Views/Settings/GroupContactsView.swift:23-47 | no | empty group |
| S34 | AddContactsToCadence / ToGroup sheets | multi-select, Add disabled when none | + in contacts views | Settings/AddContactsToCadenceView.swift:38; AddContactsToGroupView.swift:39 | no | people |
| S35 | PausedContactsView (Pro) | list with "Paused" and bulk Resume; empty (Select disabled); alert "When did you last connect?"; date picker sheet | Settings > Paused | UI/Views/Settings/PausedContactsView.swift:30-79 | no | paused people; none |
| S36 | SnoozedContactsView (Pro) | list "Snoozed until <date>"; empty; alert "Un-snooze these contacts?" | Settings > Snoozed | UI/Views/Settings/SnoozedContactsView.swift:29-70 | no | snoozed people; none |
| S37 | StatsView (Pro) | loading; ready with two charts; 30/90 day range | Settings > Stats | UI/Views/Settings/StatsView.swift:46-88 | no | pro + 90 days events |
| S38 | StatsView | empty all-time "No data yet"; empty range "No connections in this range" (hint to expand to 90 days) | no events | StatsView.swift:68-87 | no | no events; events outside 30 days |
| S39 | CadencePerformanceChart | no cadences; row with no tracked contacts; ratio percent, Ahead | Stats | UI/Views/Settings/CadencePerformanceChart.swift:17-118 | no | cadences, empty cadence |
| S40 | MethodBreakdownChart | no connections; donut with legend and percentages | Stats | UI/Views/Settings/MethodBreakdownChart.swift:17-73 | no | events across methods |
| S41 | SettingsLayout | shared row, value row, locked badge components | any | UI/Views/Settings/SettingsLayout.swift | no | none |

## Contacts tab (C)

| id | screen or surface | state | how to reach | drawing file:line | preview | fixture needed |
|---|---|---|---|---|---|---|
| C1 | ContactsListView | empty: "No people yet. Import contacts from Settings to get started." | fresh store | UI/Views/Contacts/ContactsListView.swift:55-60 | no | empty |
| C2 | ContactsListView | search with no results (.search) | type nonsense | ContactsListView.swift:61-66 | no | demo |
| C3 | ContactsListView | typical: A-Z pinned section headers, index scrubber, ContactCard rows | Contacts tab | ContactsListView.swift:97-190; Components/SectionIndexView.swift | no | demo 100+ |
| C4 | ContactsListView | row states: overdue, due soon, paused, snoozed, birthday today, never logged (same as H15-H21) | demo | via ContactCard | no | demo |
| C5 | ContactsListView | select mode: check circles, RECENT groups, action bar; Select disabled when no people | Select | ContactsListView.swift:29-35, 79-100 | no | demo |
| C6 | ContactsListView | row Dynamic Type switch (see H23, H24) | text size | ContactCard.swift:34, 45, 64 | no | long name |
| C7 | ContactsListView | Dynamic Type with section index scrubber (collision unverified) | AX size | Components/SectionIndexView.swift:33 lines | no | AX text size |
| C8 | PersonDetail from Contacts tab | same sheet as P1 | tap row | MainTabView.swift:81 | no | demo |
| C9 | Contacts empty-state wording differs from Home (H2) | both reachable on fresh store | n/a | ContactsListView.swift:55; HomeView.swift:~300 | no | empty |

## Widgets (W)

| id | screen or surface | state | how to reach | drawing file:line | preview | fixture needed |
|---|---|---|---|---|---|---|
| W1 | OverdueWidget systemSmall | at-risk: overdue count or due-soon count, first person name, subtitle ("5 days overdue" etc.) | add widget | KeepInTouchWidget/KeepInTouchWidget.swift:174-230 | yes (:447) | snapshot .placeholder |
| W2 | OverdueWidget systemSmall | birthday layout when nobody at risk and birthdaysFillWidget on (headline, name, "birthday") | no overdue, birthday within window | KeepInTouchWidget.swift:179-181, 245-270 | yes (placeholder has birthday but featured wins; no standalone) | birthday-only snapshot |
| W3 | OverdueWidget systemSmall | empty: no tracked people ("person.crop.circle.badge.plus" + message) | no data | KeepInTouchWidget.swift:182-185, 406-425 | no | Snapshot.empty (defined :~98) |
| W4 | OverdueWidget systemSmall | all caught up (tracked, logged, none at risk): green hand.wave | everyone fine | KeepInTouchWidget.swift:406-425 | no | Snapshot.allCaughtUp |
| W5 | OverdueWidget systemSmall | tracked but never logged: different empty message (#395) | imported, no log | WidgetDataProvider.emptyStateMessage; KeepInTouchWidget.swift:415 | no | hasLoggedTouch false |
| W6 | OverdueWidget systemMedium | typical: header ("N overdue" / "N due soon"), up to maxFeaturedPeople rows with group chip | add widget | KeepInTouchWidget.swift:277-385 | yes (:455) | placeholder |
| W7 | OverdueWidget systemMedium | header variants: "Upcoming birthdays", "N due soon", "N overdue", mixed; birthday rows fill free rows | varied | KeepInTouchWidget.swift:292-295, 333-339 | no | snapshot combos |
| W8 | OverdueWidget systemMedium | empty / caught up (same EmptyStateView as W3, W4) | no data | KeepInTouchWidget.swift:299-301 | no | .empty, .allCaughtUp |
| W9 | OverdueWidget | longest names (displayName vs nickname, "smallWidgetName") truncation | long names | KeepInTouchWidget.swift:~215, 372 | no | long names |
| W10 | OverdueWidget | group filter configured (GroupAppEntity), All groups default | edit widget | KeepInTouchWidget/AppIntent.swift; GroupAppEntity.swift; KeepInTouchWidget.swift:64-75 | no | groups |
| W11 | OverdueWidget | theme override light/dark from app (widgetAppTheme) | app theme set | KeepInTouchWidget.swift:112; WidgetAvatarView.swift | no | theme setting |
| W12 | OverdueWidget | placeholder (gallery) and snapshot context | widget gallery | KeepInTouchWidget.swift:18-30, 73-102 | yes (placeholder fixture) | none |
| W13 | OverdueWidget | App Group store unavailable: loader returns empty snapshot | first launch before app opened | KeepInTouchWidget/WidgetDataProvider+Loader.swift:14-40; WidgetCoreData.swift | no | no store |
| W14 | OverdueWidget | midnight second timeline entry (day-relative copy rolls) | after midnight | KeepInTouchWidget.swift:41-58 | no | time shift |
| W15 | OverdueWidget | avatar: initials on color vs photo (WidgetAvatarView) | any | KeepInTouchWidget/WidgetAvatarView.swift | no | with/without photo |
| W16 | BirthdayWidget systemSmall | free: WidgetProUpsellView (lock, "Keep In Touch Pro", "Unlock the full widget family") | free user | KeepInTouchWidget/BirthdayWidget.swift:63-70; WidgetUpsellView.swift:21 | yes (:238 for Pro path; free not previewed) | EntitlementCache false |
| W17 | BirthdayWidget systemSmall | Pro with birthday: headline, name; Pro empty ("No birthdays this week") | pro | BirthdayWidget.swift:86-125, 203-215 | yes (:238) | birthdays |
| W18 | BirthdayWidget systemMedium | Pro: "Upcoming Birthdays" rows, "+N more", countdown labels; empty | pro | BirthdayWidget.swift:126-200 | yes (:245) | 1, 4, 8 birthdays |
| W19 | BirthdayWidget | birthday today (countdownLabel "Today", headline) | birthday = today | BirthdayWidget.swift:98; WidgetDataProvider cohort labels | no | birthday today |
| W20 | OverdueLockScreenWidget accessoryCircular | free: AccessoryProUpsellView | free | KeepInTouchWidget/OverdueLockScreenWidget.swift:41-47; WidgetUpsellView.swift:47-67 | no | EntitlementCache false |
| W21 | accessoryCircular | Pro: gauge ring (overdue and due-soon fractions), digit, empty ring; fullColor vs accented/vibrant rendering | pro | OverdueLockScreenWidget.swift:66-190 | yes (:355) | snapshot variants, render modes |
| W22 | accessoryRectangular | Pro: birthday; featured overdue/due soon with "+N more"; tracked idle; untracked | pro | OverdueLockScreenWidget.swift:193-317 | yes (:363) | snapshot variants |
| W23 | accessoryInline | Pro: featured; counts; idle | pro | OverdueLockScreenWidget.swift:319-352 | yes (:371) | snapshot variants |
| W24 | Widget deep links | widget tap routes: overdue, person, birthday; free user tapping Pro upsell routes to paywall | tap widget | MainTabView.swift:141-177; DeepLinkRoute | no | free user |
| W25 | Widget configuration intent UI | Group picker, Show birthdays toggle | edit widget | KeepInTouchWidget/AppIntent.swift:22 lines; GroupAppEntity.swift | no | none |

## System surfaces: intents, notifications, tips, toasts (X)

| id | screen or surface | state | how to reach | drawing file:line | preview | fixture needed |
|---|---|---|---|---|---|---|
| X1 | LogTouchIntent (Siri/Shortcuts) | success dialog "Logged a call with <name>." (method phrases from TouchMethodAppEnum) | Siri, Shortcuts | StayInTouch/AppIntents/LogTouchIntent.swift:62; TouchMethodAppEnum.swift:27-40 | no | IntentTestHarness |
| X2 | LogTouchIntent | errors: personNotFound, saveFailed, containerUnavailable | stale contact, failure, app never opened | AppIntents/IntentError.swift:8-24; LogTouchIntent.swift:65-67 | no | stale id; no container |
| X3 | LogTouchIntent | requires authentication (device locked: system prompt) | locked iPhone | LogTouchIntent.swift:~23 | no | locked device |
| X4 | LogTouchIntent | parameter prompts: contact picker, method default text | Siri follow-up | LogTouchIntent.swift:25-50; PersonAppEntity.swift:76 | no | none |
| X5 | GetOverdueContactsIntent | returns entities (no dialog drawn by app); empty list | Shortcuts | AppIntents/GetOverdueContactsIntent.swift:20-44 | no | overdue; none |
| X6 | GetDueSoonContactsIntent | same, due soon | Shortcuts | AppIntents/GetDueSoonContactsIntent.swift:17-47 | no | due soon; none |
| X7 | OpenPersonIntent | opens app to person; stale id error | Shortcuts | AppIntents/OpenPersonIntent.swift:30-48 | no | stale id |
| X8 | App Shortcuts tiles | four tiles (checkmark, overdue, clock, person) with phrases | Shortcuts app, Spotlight | AppIntents/KeepInTouchShortcuts.swift:20-66 | no | none |
| X9 | PersonAppEntity display | contact name in Shortcuts editor rows, suggested entities | Shortcuts | AppIntents/PersonAppEntity.swift:1-117 | no | people |
| X10 | Notification: daily types | "Time to reconnect" / "Don't lose touch" / "Coming up soon"; body names list or generic; badge count; per-person variants | scheduled | Notifications/NotificationScheduler.swift:345-355, 379-399, 485-501, 701-706 | no | people in each bucket |
| X11 | Notification: grouping modes | perType, perDay (combined "Your connections today"), perPerson | settings grouping | NotificationScheduler.swift:274-282, 363 | no | grouping setting |
| X12 | Notification: hide names | privacy templates ("Time to reconnect with someone") vs name templates | privacy toggle | NotificationScheduler.swift:259, 385-387, 487-489 | no | hideContactNamesInNotifications |
| X13 | Notification: weekly digest | "Your week in touch" | digest on | NotificationScheduler.swift:410-417 | no | digest on |
| X14 | Notification: birthday single | "Birthday Today", with leap-day variant; Log Connection action | birthday today | NotificationScheduler.swift:618-640 | no | birthday today, Feb 29 |
| X15 | Notification: birthday grouped | "Birthdays Today"; no category | 2+ birthdays | NotificationScheduler.swift:649-663 | no | two birthdays |
| X16 | Notification: custom time per person | Person category with Log Connection action | person customBreachTime | NotificationScheduler.swift:485-501, 108-121 | no | Pro person |
| X17 | Notification: authorization denied | nothing scheduled; Settings shows denied section (S14) | deny | NotificationScheduler.swift:199-250 | no | denied |
| X18 | Notification actions | Log Connection from lock screen; tap opens Home or person | notification | NotificationScheduler.swift:108-121; Notifications/NotificationClassifier.swift | no | none |
| X19 | Notification test (DEBUG) | Send test notification | DEBUG Settings | SettingsView.swift:336 | no | debug build |
| X20 | TipKit LogCatchUpTip | popover/inline tip ("Log a catch-up", icon, message); donation rule 2 opens; gated by walkthrough | Home | UI/Views/Tutorial/Tips/LogCatchUpTip.swift:30-44; TipsDatastore.swift; TutorialTipGate.swift | no | tip datastore reset |
| X21 | Walkthrough overlay | 14 steps in two phases (home A, detail B): welcome, home sections, filters, search, hero, quick actions, log touch, notes, timeline, cadence/group, settings menu, wrap; spotlight cutout; step card with CTA and Skip tour | first launch tour or Replay tutorial | UI/Views/Tutorial/WalkthroughStep.swift:13-155; WalkthroughStepCard.swift:31-51; WalkthroughOverlayView.swift:25-35; SpotlightCutoutShape.swift | no | TutorialDemoData.swift |
| X22 | Walkthrough host | Home phase then detail cover with demo person | during tour | UI/Views/Tutorial/WalkthroughHost.swift:35-55 | no | demo |
| X23 | Walkthrough VoiceOver actions | Continue, Skip tutorial | VoiceOver | WalkthroughOverlayView.swift:34-35 | no | VoiceOver |
| X24 | What's New cards | registry empty: no UI built, no cards ever drawn | version upgrade | UI/Views/Tutorial/WhatsNewContent.swift:25-39; WhatsNewService.swift | no | none (gap) |
| X25 | Success toast | see H34, H35 | various | UI/Views/Shared/SuccessToast.swift:72-133 | no | none |
| X26 | Error toast | see H36 | failures | Utilities/Views/ErrorToast.swift:49-84 | no | failure |
| X27 | Person undo banner | see P15 | quick action | PersonDetailView.swift:579-600 | no | person with phone |
| X28 | Import success banner | see S7 | import | SettingsView.swift:411 | no | import |
| X29 | Privacy overlay | see H40 | background | App/PrivacyOverlayManager.swift:19 | no | none |
| X30 | System: contacts permission, notifications permission, share sheet, CNContactPicker, Open Settings | system chrome, not drawn by app | various | n/a | no | permissions reset |

## Counts per area

| area | rows |
|---|---|
| Home and logging (H) | 43 |
| Person detail and its sheets (P) | 40 |
| Onboarding (O) | 24 |
| Paywall (PW) | 11 |
| Settings and its screens (S) | 41 |
| Contacts tab (C) | 9 |
| Widgets (W) | 25 |
| System surfaces (X) | 30 |
| Total | 223 |

## Gaps and caveats

- Line numbers marked with "~" or "(offset ...)" were read from filtered greps and are approximate; the rest were read directly. PW1-PW7 line numbers inside PaywallView.swift are approximate (a grep from line 22 was used); re-grep before citing.
- Not read in full: UI/DesignSystem.swift, the Settings editor sheets (GroupEditorSheet, SettingsLayout), SectionIndexView, SelectedAvatarChips (not placed in a screen; used where selection chips show, probably the bulk modal), NotificationClassifier, UserNotificationCenterProtocol, PersonAppEntity internals, WidgetAvatarView.
- C7 (index scrubber with Dynamic Type), O19 (denied notifications at onboarding) and P8 (birthday today on detail hero) are unverified guesses at a state, marked "verify".
- What's New has data structure and service only; no view exists (X24).
- The 7 widget previews all use `.placeholder`, so no widget empty, caught-up, free-upsell or birthday-only state has a preview.
