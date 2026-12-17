# Round 2 proposals: Keep In Touch redesign

**Counts.** 426 findings in, deduped to 236 rows (`design/audits/2026-12-15-triage.md`): 189 feed proposals, 15 feed the bug list, 14 keep stock, 18 dropped (preview artifacts, premises the code or rebuilt renders disprove, invariant conflicts, out of scope).
**Proposals: 39.** Foundation 8 (P1-P8), screens 22 (P9-P30), widgets and system 2 (P31-P32), notification wording 1 (P33), iconography and the app icon 2 (P34-P35), motion 4 (P36-P39).
**Visual only: 24. Behavior or UI flow: 15**, of which 10 are strong recommendations (P7, P8, P9, P14, P16, P20, P22, P26, P28, P30) and 5 are close calls (P12, P13, P21, P24, P27).
**Bugs: 13** (B1-B13), 12 confirmed or reproduced and 1 suspected, listed at the end. I44 and I46 are excluded (filed separately).
**Most user impact:**
1. P10 Home register rows: the screen people open every day, read at a glance (stamp, name, status, days).
2. P9 Home top: the first thing on Home answers "whose turn is it?" instead of naming the app.
3. P17 Person detail title block and status: the status leads, in words, under the name.
4. P14 Log sheet: the most frequent action names the person and stops breaking words at large sizes.
5. P1 Color tokens: one accent, and about a dozen text colors that fail AA today now pass.
The tour card after onboarding (G3) is not a production bug: the recording ran under `-uiTesting`, which splits the app across two stores (B1).

## How to read this

- Each proposal: problem with evidence, proposal, why, size, invariant risk, dependencies, implementation spec, kind, after render.
- Kind is "visual only" or "changes a behavior or a UI flow" (R1.2: what a control does, where it is, which steps exist, or what is confirmed). The second kind is a strong recommendation or a close call with options.
- Evidence uses the triage keys: `home-light-1 t4` is tile 4 of `docs/screens/2026-12-15-design-audit/baseline/home-light-1.jpg`; "T12" is triage row 12. Code paths are under `StayInTouch/StayInTouch/` unless they start with `KeepInTouchWidget/`.
- After-render "before" files: `M/` is `/private/tmp/claude-501/s/907370551534/scratchpad/renders/r2/matrix/`, with variants `light`, `dark`, `ax3-light`, `ax5-dark`, `contrast-light`. Paywall and widgets have no matrix folder, so they pair with rebuilt sheet tiles.
- Contrast figures are computed from token hex values with DESIGN.md's formula.

## Rulings (2026-12-15)

Brad ruled on 2026-12-15. Where this block and a section below disagree, this block wins.
- All 39 proposals are accepted as recommended. Close calls: P12 keeps the tab bar while selecting, P13 keeps the full-screen cover, P21 keeps the Remove confirmation, P24 pins the purchase block at accessibility sizes (about 55% of the screen at AX 5, accepted), P27 keeps the Appearance setting.
- Bugs: B1-B12 filed; B13 not filed (the haptics device check covers it).
- Q1-Q7 as recommended: DESIGN.md's six open questions, plus the days-column weight (the number in `secondaryText`).
- "Say hello" replaces "Your turn" everywhere in these proposals: the section "Say hello", the Home headline "Say hello to 3 people.", the detail headline "Time to say hello.", the notification title "Say hello". Rows and widgets drop the section word ("11 days past due", "5 days past due"); VoiceOver keeps it. DESIGN.md's Voice table is the source of truth and overrides any "Your turn" string below.
- Changed 2026-12-16: back to "Reach out" (PR-7 wording rolled back, #487). DESIGN.md's Voice table has the strings: the section "Reach out", the Home headline "3 people to reach out to" or "Reach out to Kate.", the detail headline "Time to reach out.", the notification title "Reach out".
- Stamp spacing, the initials' size and the remove X as a badge on the stamp's top-trailing corner follow DESIGN.md's Stamp spacing section, which overrides the stamp and chip details in P4, P12(e) and P15.

## Decisions for Brad

Behavior and flow changes, strong recommendations first (accept all, or pick):

| # | Proposal | Change | Invariants |
|---|---|---|---|
| 1 | P7 Toasts | Toasts move to the bottom; one at a time, an Undo toast is never replaced | I4, I7, I17, I57 |
| 2 | P8 Dialogs | Deletes and the resume prompt become confirmation dialogs (same choices); OK-only success alerts become toasts | I3, I9, I10, I12, I17 |
| 3 | P9 Home top | The large title goes (search sits in the toolbar); a visible "Clear" when filtered | I18, I60 |
| 4 | P14 Log sheet | "More" methods open a menu instead of a second sheet | I2 |
| 5 | P16 Unsaved changes | Swipe-down is blocked on a changed form; Cancel asks Discard or Keep editing | I2, I3 |
| 6 | P20 Contact Settings | Snooze presets in a menu; editors push inside the sheet; New group in the empty group list | I11, I13, I53 |
| 7 | P22 Onboarding | The primary action sits in one place on every step; at accessibility sizes the secondary actions scroll with the text | I22, I60 |
| 8 | P26 Settings | "Reset last contact dates" gets its own section | I19 |
| 9 | P28 Manage lists | Edit and bulk actions hide while a list is empty; New group on the empty Groups list | I9-I12 |
| 10 | P30 Contacts | Empty Contacts gets "Add from Contacts"; search hides while empty | I15, I18 |

Close calls:

| # | Proposal | Options | Recommendation |
|---|---|---|---|
| 11 | P12 Select mode | Keep the tab bar while selecting, or hide it | Keep it: the selection spans Home and Contacts (I6) |
| 12 | P13 Fresh start | Full-screen cover, or a sheet where swipe means "Not now" | Keep the cover: no accidental 30-day holds |
| 13 | P21 Remove person | Keep the confirmation, or Undo only (the gate's fix) | Keep it: I17 says Remove confirms first |
| 14 | P24 Paywall at AX sizes | Purchase block scrolls (today), or stays pinned | Pin it: Ask to Buy's pending message stays visible (I54) |
| 15 | P27 Appearance | Keep the in-app setting, or remove it | Keep it: removal flips existing users' choice to System |

DESIGN.md's six open questions, folded into proposals:

| # | Question | Where | Recommendation |
|---|---|---|---|
| 16 | 1. Postmark after a fresh start | P5 | From the newest `TouchEvent`: a postmark records a real touch |
| 17 | 2. Group names on register rows | P10 | Only while searching or filtering by group |
| 18 | 3. Stamp field palette | P4 | Mute the eight fields toward paper, keep the hues distinct |
| 19 | 4. The Contacts disclosure | P22 | A one-line footnote on the Contacts step |
| 20 | 5. Due today in brick | P1 | Yes: it is in the overdue bucket (I23) and reads "Your turn, due today" |
| 21 | 6. Stamps beyond H2's surfaces; widget type | P4, P31 | Yes, 24 pt stamps; New York names in widgets |

Also decided inside visual proposals: days-column weight (P10, recommend secondary text so the brick status leads) and the subline gap (P9, 24 pt).

One line to take every recommendation: **"go"**.

---

## Foundation

### P1. Color tokens and contrast

**Kind:** visual only. Folds in DESIGN question 5.

**Problem.** Green is the accent on every control (T1; `home-light-1 t1,t8`). White on the dark-mode green is 3.42:1, failing on every prominent button (T2; `home-dark-1 t1,t8`, `onboarding-dark-1 t1-4`). System secondary text is 3.44:1 on white and 3.29:1 on #F2F2F7 (T3; `UI/DesignSystem.swift:25`, `UI/Views/Onboarding/OnboardingStepLayout.swift:36`). Orange and green status colors are used as text at 2.2:1 (T5; `NotificationSettingsView.swift:104,151,206`, `ImportPreviewView.swift:105-130`, `CadencePerformanceChart.swift:86-106`). Group pills sit at 1.99-3.15:1 (T6; `DesignSystem.swift:615-630`). The snooze value is purple at 3.7:1 (T9). Toggles use two greens (T18). The widget's colorsets are empty (T17). There is no Increased Contrast step (T12), and Home's ground changes from white to gray when the first person arrives (T16).

**Proposal.** Put DESIGN.md's color table into `DS.Colors`: `ink` #1F3B63 / #93B4E3, `pastDue` #A8321F / #FF8C73, `paper` #FAFAFB / #0E1014, `secondaryText` #5C6170 / #A0A7B4, `onInk` #FFFFFF / #0E1014, `stampPaper`, `stampEdge`. Set `AccentColor` in both asset catalogs to ink. Give the `adaptive` helper an `accessibilityContrast` branch (`secondaryText` steps to #414957 / #C3CAD5). Retire the green, red, orange and purple text and fill tokens (`statusOverdue`, `statusDueSoon`, `statusAllGood` as text, `heroAccentGreen`, `filterAccent`, `settingsSnoozeActive`) as their call sites move. Set one tint at the root and remove per-control tints. Paper goes on Home, Contacts, person detail and onboarding; sheets, Settings and the paywall keep system grounds. The widget-facing subset (paper, ink, pastDue, secondaryText, stamp colors) goes in one file under `Shared/` that both targets compile. Group colors stay the user's data, shown only as a small dot (P17, P28).

**Decision (DESIGN question 5): due today in brick.** Options: (a) brick on every line in the overdue bucket, "due today" included; (b) brick only from 1 day past due. Recommend (a): I23 puts due today in the overdue bucket, the row already reads "Your turn, due today", and (b) would mix colors inside the "Your turn" section.

**Why.** WCAG 1.4.3 (4.5:1 for text); house style "one accent, status color only where something needs attention"; DESIGN.md Color.

**Size:** M. **Invariant risk:** I57 (AA through adaptive tokens, never `colorScheme` in views), I27 (emphasis only on overdue and due soon; dropping it from due soon is allowed), I47 (widgets read the same tokens). **Dependencies:** none; every screen proposal uses it.

**Implementation spec.**
- Files: `UI/DesignSystem.swift` (`DS.Colors`, `adaptive`), `Assets.xcassets/AccentColor.colorset` and `KeepInTouchWidget/Assets.xcassets/{AccentColor,WidgetBackground}.colorset`, a new `Shared/` token file, `MainTabView.swift:58` (root tint), every `.tint(.green)` and status-text call site listed in T5.
- Acceptance: rerun DESIGN.md's contrast snippet for every new pair and paste the output into the PR. Renders of Home typical (light, dark, Increased Contrast), detail overdue (dark), Settings Notifications (light).
- Motion: none.
- Tests: no unit test pins a color. `ContactRowStatusTests` checks emphasis flags; rerun it. Full suite.

**After render.** States: Home typical in light and dark (ink tint, brick only on past-due lines); Home with Increased Contrast; Settings Notifications. Before: `M/home/light/03-h6-typical.png`, `M/home/dark/03-h6-typical.png`, `M/home/contrast-light/03-h6-typical.png`, `M/settings/light/04-s13-notifications-typical.png`.

### P2. Type roles

**Kind:** visual only.

**Problem.** SF Pro everywhere; nothing in New York (T19; `onboarding-light-1 t2` against `hy t7`). Tracked all-caps labels in Contact Settings, "RECENT" and widget chips (T20; `PersonSettingsSection.swift:443`, `RecentGroupsSection.swift:22`, `KeepInTouchWidget.swift:394`). Widget chip text at 10 pt (T21). Numbers change without tabular digits (T23; `PersonHeroStatusView.swift:27-28`, `HomeView.swift:191`). Bold Text can't be judged from previews (T24).

**Proposal.** Add named roles to `DS.Typography` from DESIGN.md's type table: New York (`Font.system(_:design: .serif, weight:)`) for the Home headline (largeTitle bold), person name and onboarding title (largeTitle bold), detail status headline (title2 semibold), row name (title3 semibold), days number (title2, `monospacedDigit()`), ledger date (body, `monospacedDigit()`), P.S. mark (headline bold, ink) and note (body italic), app name on onboarding (headline semibold, ink). SF Pro for everything else. Section labels in SF Pro subheadline semibold, sentence case; delete `.textCase(.uppercase).tracking(0.5)` and `DS.Spacing.sectionHeaderTracking(scheme:)`. Every number column gets `monospacedDigit()`. No text under 11 pt anywhere, widgets included.

**Why.** DESIGN.md Type ("hierarchy from size, weight and space; no tracked caps"); HIG 11 pt minimum; house style.

**Size:** M. **Invariant risk:** I57 (text styles scale with Dynamic Type). **Dependencies:** none.

**Implementation spec.**
- Files: `UI/DesignSystem.swift` (`DS.Typography`), `PersonSettingsSection.swift:441-444`, `RecentGroupsSection.swift:22`, `HomeView.swift:186-200`, `PersonHeroStatusView.swift:27`.
- Acceptance: Home and detail at default, AX3 and AX5 in light and dark. Bold Text on a device (screenshots in the PR), since `.previewBoldText()` renders regular weight.
- Tests: none pinned. Full suite.

**After render.** States: Home row and headline at default and AX5; detail status at default; Contact Settings headers in sentence case. Before: `M/home/light/03-h6-typical.png`, `M/home/ax5-dark/03-h6-typical.png`, `M/persondetail/light/01-p2-overdue.png`, `M/persondetail/light/16-p26-contact-settings.png`.

### P3. Voice and copy pass (in-app strings)

**Kind:** visual only.

**Problem.** Title Case on buttons, titles and alerts (T25). Retired or mixed words: "Overdue by", "Last talked", "Reach out", "people to reach out to", "folks", "activities", "Biweekly" beside "Bi-Weekly", "cadences" beside "Frequencies", "Insights" beside "Stats & insights", "Un-snooze All", em dashes, "Welcome Back!" (T26). `A · B` meta strings (T28). This year's year on dates (T29). Nicknames in parentheses (T30). Evidence: `home-light-1 t4,t6`, `settings-light-4 t3,t5,t6`, `persondetail-light-2 t2,t6,t9`, `onboarding-light-1 t2-5`.

**Proposal.** Apply DESIGN.md's Voice table across app strings: sentence case ("Log a connection", "Time of day", "Get started", "Allow access", "Restore purchases", "Not now", "Set a reminder date"); "Your turn", "past due", "Coming up", "Later"; "Last in touch 3 weeks ago, by text"; "connections" (never "activities"); the UI's "Frequency" everywhere; "Goes by Max"; digits; dates as "Jan 13" with the year only when it isn't this year; no "!", no em dashes, no middots (commas and sentences instead). System alert titles in sentence case. Untouched: Siri phrases and intent titles (I58), the notification action "Log Connection" (I42, I59), "Resumed tracking" and export keys (I60). Plurals are B5.

**Why.** DESIGN.md Voice; house style Never list (`A · B · C`, em dashes).

**Size:** M. **Invariant risk:** I27 (words never over-claim), I58, I59, I60: the UI launch test passes on the "Keep In Touch" title or the "Get Started" button, and both change (P9 drops the title), so `StayInTouchUITests.swift:31-39` changes in the same PR. **Dependencies:** P9 for the launch test.

**Implementation spec.**
- Files: `UI/Views/Home/ContactRowStatus.swift`, the detail status-line builder behind `PersonHeroStatusView`, `HomeViewModel` summary, `FreshStartPromptView.swift`, onboarding views, `PaywallView.swift`, Settings views, `StatsView.swift`, `ContactAccessAlerts.swift`, `SettingsLayout.swift`.
- Acceptance: a before-and-after string table in the PR; Home, detail and onboarding renders.
- Tests affected: `ContactRowStatusTests`, `PersonHeroStatusLinesTests`, `FrequencyCalculatorTests` ("Overdue by", "Last talked", "Not logged yet"), `HomeShellViewModelTests` ("to reach out"), `StayInTouchUITests` ("Get Started"). "All caught up" stays, so `HomeViewModelTests`, `WidgetDataProviderTests` and `AccessoryWidgetLogicTests` keep passing.

**After render.** States: Home typical rows; detail overdue; log sheet title. Before: `M/home/light/03-h6-typical.png`, `M/persondetail/light/01-p2-overdue.png`, `M/home/light/20-h27-log-sheet-typical-form.png`.

### P4. The stamp component

**Kind:** visual only. Folds in DESIGN questions 3 and 6.

**Problem.** Round initials avatars everywhere; dark-mode fields go muddy (T31; `home-light-1 t4`, `home-dark-1 t4,t6`, `persondetail-light-1 t3`, `widget-light-1 t1,t6`). The avatar view reads `colorScheme` (T13; `UI/Views/Components/ContactPhotoView.swift:14,39,43`). Widget initials are white on every palette color, 1.38-2.78:1 (T36; `KeepInTouchWidget/WidgetAvatarView.swift:37`). The prototype's initials read small at row size (T33).

**Proposal.** Build `StampView` and `PerforatedEdge` under `Shared/` (both targets) to DESIGN.md's spec: semicircle notches at a pitch of 0.2 x width and radius 0.065 x width, `stampPaper` fill, `stampEdge` stroke of max(0.75, 0.022 x width) pt plus a hairline shadow, a field inset 0.12 x width holding the contact photo (aspect fill) or the avatar color with initials in SF Pro Compressed bold at 0.42 x width. Height 1.2 x width. Sizes: rows 36 (`@ScaledMetric(relativeTo: .body)`, cap 52), detail 64 (`relativeTo: .title`, cap 96), onboarding hero 72 and sample 30, widgets 28, chips 24. Hidden from VoiceOver. Colors come from adaptive tokens built from `AvatarColors`' pairs, so no view reads `colorScheme`. The app keeps the photo loading and cache from `ContactPhotoView`; the widget draws initials only.

**Decision (DESIGN question 3): stamp field palette.** Options: (a) keep the eight saturated fields (#FF6B6B, #FFD93D and so on); (b) mute them toward paper, keeping eight distinct hues and dark paired initials at 4.5:1 or more. Recommend (b): the coral field beside brick text reads as a status color (`hy t1-2`), and people stay distinguishable by hue. The prototype computes the muted values with the contrast snippet.

**Decision (DESIGN question 6, part 1): stamps beyond H2's four surfaces.** Recommend yes: 24 pt stamps on select-mode chips, recent groups and the bulk sheet (P12, P15). Otherwise round avatars survive beside stamps.

**Why.** H2; DESIGN.md Iconography; I57; the repo rule against `colorScheme` in views.

**Size:** L. **Invariant risk:** I57 (decorative and hidden; names carry the person), I34 (photos fetched by `cnIdentifier`, never stored). **Dependencies:** P1 (stamp tokens).

**Implementation spec.**
- Files: new `Shared/Stamp/StampView.swift`, `Shared/Stamp/PerforatedEdge.swift`; retire `ContactPhotoView`'s drawing and `WidgetAvatarView`; port from `DLStamp`, `DLPerforated` and `HYStamp` on `design-lab` without the `DL` prefix.
- Acceptance: a stamp sheet at 24, 28, 36, 64 and 72 pt in light and dark, with a photo and with initials, at default and AX5 (row cap 52). Initial contrast for all eight fields from the snippet.
- Tests: add a test that the stamp is hidden from accessibility and that sizes clamp at the caps.

**After render.** States: stamp sheet at five sizes, light and dark; Home row at AX5. Before: `M/home/light/03-h6-typical.png`, `M/persondetail/light/00-p1-typical.png`, `M/home/ax5-dark/03-h6-typical.png`.

### P5. The postmark component

**Kind:** visual only. Folds in DESIGN question 1.

**Problem.** Person detail has no postmark; nothing on the screen is specific to the app (T35; `persondetail-light-1 t1` against `hy t4`).

**Proposal.** Build `PostmarkView` and `CancellationLines` under `Shared/Stamp/`: an ink double ring (outer stroke 0.035 x size, inner 0.018 x size, inset 0.09 x size), the method word above a short rule and the date below ("TEXT" over "NOV 21"; "NOV 2025" for an earlier year), rotated -9 degrees, three wavy cancellation lines. Ring 0.85 x stamp width; the stamp shifts 0.5 x width to the trailing side; ring top at 0.62 x width. Detail only (H3). Nothing logged: no postmark. Hidden from VoiceOver; the status body says the same in words.

**Decision (DESIGN question 1): which touch the postmark shows after a fresh start.** Fresh start sets `lastTouchAt` to now with no event (I19). Options: (a) the newest `TouchEvent`: true to the ledger, but after a fresh start its date disagrees with the days column until the next log; (b) the headline fields (`lastTouchAt`, `lastTouchMethod`): agrees with the days column, but prints a method on a day nothing happened. Recommend (a): a postmark records a real touch, and the ledger directly below shows the same entry.

**Why.** H3; DESIGN.md Iconography.

**Size:** M. **Invariant risk:** I19 (no event written by fresh start), I3 (after a delete the postmark follows the newest remaining event), I27 (days and status still come only from `lastTouchAt`). **Dependencies:** P4.

**Implementation spec.**
- Files: new `Shared/Stamp/PostmarkView.swift`, `Shared/Stamp/CancellationLines.swift`; a small pure function choosing the postmark content from the person's events.
- Acceptance: detail renders (below), light and dark.
- Tests: unit tests for the content function (newest event, earlier-year format, no events gives none, after a delete).

**After render.** States: a touch this year; a touch from last year; never logged (no postmark); after a fresh start. Before: `M/persondetail/light/00-p1-typical.png`, `M/persondetail/light/06-p7-never-logged.png`.

### P6. iOS 26 target, API cleanup and the app shell

**Kind:** visual only (the target is decided, R1.1).

**Problem.** Dead `#available` gates (T37; `MainTabView.swift:143-151`, `PersonDetailModal.swift:107-113`, `PaywallView.swift:233-241`, `ContactPickerView.swift:216-229`). Deprecated or soft-deprecated APIs: `openAppWhenRun` on four intents (deprecated in 26.0), `tabItem`, `toolbar(_:for:)`, `NavigationLink(destination:)`, `Task.sleep(nanoseconds:)`, `accentedIfAvailable` (T38). A generated launch screen and a bare spinner at the root (T39; `project.pbxproj:740,776,812`, `ContentView.swift:20-21`).

**Proposal.** Set `IPHONEOS_DEPLOYMENT_TARGET = 26.0` on every target. Collapse the dead gates to their iOS 26 branch. Intents: `static var supportedModes: IntentModes` with `.background` for Log, Get Overdue and Get Due-Soon, and `.foreground(.immediate)` for Open Contact (check against `openAppWhenRun = true` behavior). Tabs: `Tab("Home", systemImage: "house", value: 0)` and so on, keeping the values 0-2. `toolbarVisibility`, closure-form `NavigationLink`, `Task.sleep(for:)` (delete `DS.nanoseconds`), inline `widgetAccentable()`. Launch screen: a `UILaunchScreen` dictionary with a `Paper` colorset; the root shows the paper color instead of `ProgressView()` while settings load. This unlocks `safeAreaBar`, `ConcentricRectangle` and the system section index for P12, P18, P22, P24 and P30, with no fallbacks.

**Why.** R1.1; DESIGN.md "iOS 26 APIs land only after the target"; the SDK's deprecation of `openAppWhenRun`.

**Size:** M. **Invariant risk:** I43-I45 (log and query intents still run without opening the app; Open Contact opens it), I49 (tab indices 0-2), I58. **Dependencies:** none.

**Implementation spec.**
- Files: `project.pbxproj`, the four intents in `AppIntents/`, `MainTabView.swift`, `OnboardingFlowView.swift:75-76`, `SettingsView.swift:271,297`, `ErrorToast.swift:20`, `PersonDetailView.swift:217`, `SettingsView.swift:61`, `Notifications/NotificationScheduler.swift:182`, `OverdueLockScreenWidget.swift:182-189`, `PersonDetailModal.swift`, `PaywallView.swift`, `ContactPickerView.swift`, `ContentView.swift:20-21`, `Info.plist`.
- Acceptance: a 0-warning build; cold-launch screenshot against Home's first frame.
- Tests: a grep finds no test on `openAppWhenRun`; add one per intent asserting `supportedModes`. Full suite.

**After render.** States: launch screen; Home's first frame; tab bar. Before: `M/home/light/28-h39-tab-bar.png`.

### P7. Toasts and banners

**Kind:** changes a UI flow (where feedback appears and which message wins). **Strong recommendation.**

**Problem.** The toast is a saturated green or red slab over the toolbar, hiding Select and Filter for 5-10 s (T8, T44; `S/log-home-4 t1-2`). The error toast is white on red at 3.55:1 (T7). At accessibility sizes the fixed-width action chip squeezes the message and the X clips (T46; `home-ax5-dark-3 t6`, `persondetail-ax5-dark-4 t1-2`, `SuccessToast.swift:89-122`). Close buttons have no 44 pt target (T47). Success and error toasts are independent overlays on different views with no shared rule, so they can overlap (T45; `MainTabView.swift:80`, `ContentView.swift:44`). On onboarding the error toast covers back and progress (T51).

**Proposal.** One toast component for success, Undo and error: a neutral material surface, message in `text`, an outline symbol in `secondaryText` (checkmark or `exclamationmark.triangle`), the action in ink. Placement: the bottom of the screen, above the tab bar on Home and Contacts, above the Log button on detail (the quick-action Undo banner moves there too), below the navigation controls on onboarding. One queue: a new toast replaces a plain one; a toast with Undo or "Forgot someone?" is never replaced during its window, and an error arriving then waits until it ends. Accessibility sizes: message first, then the action, then close, at full width inside the safe area. Close button 44 pt. Durations unchanged: 5 s, and 10 s with VoiceOver when there is an action. The VoiceOver announcement and error-toast label ship earlier as B7 and B8.

**Why.** House style (color only where needed; nothing hidden); HIG (feedback doesn't cover navigation); I57. Drawback: the toast moves from the top, where people have seen it so far.

**Size:** M. **Invariant risk:** I2 (success only after the write), I4 and I17 (Undo exists and stays reachable), I7, I57 (10 s with VoiceOver). **Dependencies:** P1, P36; B7-B9 can ship first.

**Implementation spec.**
- Files: merge `UI/Views/Shared/SuccessToast.swift` and `Utilities/Views/ErrorToast.swift` into one `UI/Views/Shared/Toast.swift` with one manager mounted once; `PersonDetailView.swift:193-199,558-600` (Undo banner); `SettingsView.swift:411-428` (import banner becomes a toast).
- Acceptance: success with "Forgot someone?" at default and AX5; error; detail Undo banner; Remove Undo on Home.
- Motion: arrives with `Motion.standard` from the bottom edge with opacity; opacity only with Reduce Motion.
- Tests: `PersonRemovalTests` (`displayDuration`); new tests for the queue rule (an error waits behind an Undo toast; a plain toast is replaced).

**After render.** States: success with "Forgot someone?" (default and AX5); error; detail Undo banner. Before: `M/home/light/25-h34-success-toast-with-action.png`, `M/home/ax5-dark/25-h34-success-toast-with-action.png`, `M/home/light/26-h36-error-toast.png`, `M/persondetail/light/30-p39-removed-toast-with-undo.png`.

### P8. Dialogs and confirmations

**Kind:** changes a UI flow (how deletes and the resume prompt are confirmed; two alerts become toasts). **Strong recommendation.**

**Problem.** Destructive deletes confirm with centered alerts (T52; `EditTouchModal.swift:73`, `PersonDetailView.swift:351-353`, `ManageGroupsView.swift:85`, `ManageCadencesView.swift:116`). The resume prompt is an alert with four buttons (T53; `PausedContactsView.swift:62-78`, `PersonDetailView.swift:346-350`); the gate's fix (drop Skip) would break I12. "Import Complete" and "No New Contacts" are OK-only alerts reporting non-events (T54; `DataSettingsView.swift:105-109`, `ContactAccessAlerts.swift:29-33`).

**Proposal.** Deletes: `confirmationDialog` attached to the triggering button, destructive action first, with the consequence as the title ("Delete this connection?") and "This can't be undone." as the message. Resume: a `confirmationDialog` titled "When did you last connect?" with "Today", "Pick a date" and "Skip" (all three kept). Remove person keeps its confirmation, now a dialog from the More menu (P21). "No New Contacts" becomes a toast: "Everyone in Contacts is already here." The "Import Complete" alert becomes a toast when no match sheet follows. Failures ("Import Failed", "Couldn't save") stay alerts.

**Why.** HIG (action sheets for destructive choices tied to a control; alerts for decisions); the gate rules flow-confirmationdialog-destructive, flow-alert-button-grammar, flow-alerts-actionable-only. Drawback: none of substance; the dialogs rise from the bottom.

**Size:** S. **Invariant risk:** I3 (delete confirms, "This can't be undone"), I9, I10, I12 (Today, Pick Date, Skip all stay), I15, I17, I21. **Dependencies:** P7 (toasts).

**Implementation spec.**
- Files: `EditTouchModal.swift:73`, `PersonDetailView.swift:341-369` (`detailAlert` cases), `ManageGroupsView.swift:85`, `ManageCadencesView.swift:116`, `PausedContactsView.swift:62-78`, `DataSettingsView.swift:105`, `ContactAccessAlerts.swift:29`.
- Acceptance: renders of each dialog in light.
- Tests: run the suite; add a test that the resume path still offers three outcomes if the choice is modeled in a view model.

**After render.** States: delete-connection dialog on Edit connection; resume dialog on Paused; the "already here" toast. Before: `M/persondetail/light/15-p22-edit-connection-sheet.png`, `M/settings/light/28-s35-paused-contacts.png`, `M/home/light/29-h41-contact-access-alert-limited.png`.

---

## Screens: Home

### P9. Home top: the headline, caught up and the filter line

**Kind:** changes a UI flow (the large title goes, so search sits in the toolbar area; a visible Clear for filters). **Strong recommendation.**

**Problem.** The first and largest element is the app's name; the answer ("5 people to reach out to") sits below the search field and truncates at AX5 (T66; `home-light-1 t4-6`, `devices-1 t3-4`, `home-ax5-dark-1 t4`). Four leading edges (T67). The caught-up message is the quietest text (T68; `home-light-1 t5`). An active filter shows only as a glyph fill, nothing names it, and VoiceOver hears no value (T69; `home-light-1 t7`). In the prototype, the AX5 headline fills the first screen (T70; `hy t3`), the subline gap is about 64 pt against the spec's 16 (T71), and the copy says "This week" against the spec (T82). A birthday today shows only as a gift glyph (T72).

**Proposal.** Remove Home's large navigation title. Toolbar: Select leading, Filter trailing; `.searchable` stays and shows in the toolbar area. First list row at the 24 pt edge: the New York headline sentence ("Your turn with 3 people.", "2 people coming up soon.", "Next up: Kate Bell, in 4 days.", "All caught up."), then the subline in `secondaryText` ("2 more coming up soon.", "No one needs a nudge today.", "Anna's birthday is today."). 24 pt from the subline to the first section label. With a filter on, the headline is hidden (spec) and a `secondaryText` line names the filter ("Showing Monthly, Friend") with "Clear" in ink; the Filter button gets an accessibility value ("2 filters on"). At accessibility sizes the subline is dropped so the first row is on screen. Caught-up conditions are unchanged (`HomeViewModel.showsAllCaughtUpBanner`).

**Why.** DESIGN.md Home top; house style "one clear place for the eye to land"; I27. Drawback: the app name leaves Home (the tab bar still says Home).

**Size:** M. **Invariant risk:** I18 (search debounce and cap, filters, "Clear filters" resets both), I27 (caught-up never over-claims), I60 (launch test). **Dependencies:** P1, P2, P3, P10.

**Implementation spec.**
- Files: `UI/Views/Home/HomeView.swift` (title, `summaryView` at 186-200, toolbar at 320-370), `HomeViewModel` summary strings, `UI/Views/Home/AllCaughtUpView.swift`.
- Acceptance: Home on iPhone 17e (390 pt) and 18 Pro Max (440 pt) as well as 18 Pro; AX5 with the first row visible.
- Motion: the count changes in place (P38).
- Tests: `HomeShellViewModelTests`, `HomeViewModelTests`, `StayInTouchUITests` (with P3).

**After render.** States: someone past due; caught up; filter active; AX5 typical. Before: `M/home/light/03-h6-typical.png`, `M/home/light/04-h8-all-caught-up-banner.png`, `M/home/light/06-h11-filter-active-frequency-and-group.png`, `M/home/ax5-dark/03-h6-typical.png`.

### P10. Home register rows

**Kind:** visual only. Folds in DESIGN question 2 and the days-column weight.

**Problem.** Rows sit in inset-grouped cards on gray (T73; `home-light-1 t4-10`). No days column (T74). Status jumps between trailing and line 2 (T75). Long names truncate to "(…" below xxLarge (T76; `ContactCard.swift:104`, `devices-1 t3` against `t4`). Groups are appended to the status line (T77). Rows are loose (T78). At accessibility sizes status falls under the tab bar (T79). Due soon is orange (T10). `ContactCard` reads `colorScheme` (T13). In the prototype "Your turn" appears five times above the fold (T80) and the days number outweighs the brick status (T81).

**Proposal.** A plain `List` on paper with `scrollContentBackground(.hidden)` and hairlines from the name's leading edge. A row: the stamp (36 pt, top-aligned), 14 pt, then the name block: the name (New York title3 semibold, up to 2 lines), "Goes by Max" in `secondaryText`, the status line (subheadline; brick on past-due lines, `secondaryText` otherwise); then the days column on the trailing edge, on the name's first baseline: the number (New York title2, `monospacedDigit()`) over "days" (caption), "–" when nothing is logged, counted from `lastTouchAt` only. Row padding 8 pt, row height at least 44 pt. Sections "Your turn", "Coming up", "Later". Rows under "Your turn" say "11 days past due" or "Due today"; the VoiceOver label keeps "Your turn". At accessibility sizes the row stacks: stamp, name block, "9 days since last touch". Row actions unchanged. The new row replaces `ContactCard` and is shared with Contacts (P30).

**Decision (DESIGN question 2): group names on rows.** Search matches group names (I18). Options: (a) a secondary groups line on every row; (b) the line only while searching or filtering by group; (c) never on rows (VoiceOver label only). Recommend (b): a search hit by group shows its reason, and rows stay two lines the rest of the time.

**Decision: days-column weight.** Options: (a) the number in `text` (prototype); (b) the number in `secondaryText` regular so the brick status leads; (c) the column shows days past due. Recommend (b). (c) would count from the due date, which includes the cadence anchor, against DESIGN.md's Voice table and I27.

**Why.** DESIGN.md Register; house style (cards only for distinct objects; shared edges); H1-H3.

**Size:** L. **Invariant risk:** I5 (swipe, context menu, VoiceOver "Log connection" action), I12, I18, I26 (bucket order), I27 (days only from `lastTouchAt`; status precedence), I57. **Dependencies:** P1-P4.

**Implementation spec.**
- Files: replace `UI/Views/Home/ContactCard.swift` with a register row in `UI/Views/Home/`; `ContactRowStatus.swift` (words); `HomeView.swift` `personSection`; `DesignSystem.swift:455-467` (scheme helpers go).
- Acceptance: typical in light and dark; the long-name fixture at 390 pt; AX5 stacked; searching by group name.
- Tests: `ContactRowStatusTests` (strings and accessibility label); new tests for the days value (from `lastTouchAt`; nil gives "–").

**After render.** States: typical; long name at 390 pt; AX5; search by group. Before: `M/home/light/03-h6-typical.png`, `M/devices/home-typical-iphone-17e.png`, `M/home/light/16-h22-row-long-name-nickname-four-groups.png`, `M/home/ax5-dark/18-h24-row-dynamic-type-accessibility1-long-name.png`.

### P11. Home empty states

**Kind:** visual only.

**Problem.** "No people yet" is a centered stack with a small green capsule; at AX5 the button wraps, clips and sits under the tab bar because the empty state is a non-scrolling overlay (T85; `home-ax5-dark-1 t1`, `HomeView.swift:175,282-310`). When everyone is paused, Home says "No people yet" (T86, fixed as B3). The page ground changes with the state (T16).

**Proposal.** Each empty state as a scrolling, leading-aligned block at the 24 pt edge on paper, with bottom margins clear of the tab bar: the New York headline, a `secondaryText` line, and one ink action as a full-width capsule (`controlSize(.large)`, label wraps). No people: "No people yet" / "Add the people you want to keep in touch with." / "Add from Contacts". Filter matches nobody: "No matches" / "No one matches these filters." / "Clear filters". Everyone paused (after B3): "Everyone is paused." / "Paused people are on the Contacts tab." (words only, no new control). Search with no results keeps the system view.

**Why.** House style (no centered stacks; one clear action); HIG 44 pt; I27.

**Size:** S. **Invariant risk:** I12, I15 (Home empty state stays an Add from Contacts entry point), I18, I27. **Dependencies:** P1, P2, B3.

**Implementation spec.**
- Files: `HomeView.swift:282-310` (move from `.overlay` into the list or a `ScrollView`).
- Acceptance: each state at default and AX5. H5 has no before render (the preview never showed it), so render it fresh.
- Tests: the B3 test.

**After render.** States: no people (default and AX5); filter matches nobody; everyone paused. Before: `M/home/light/00-h2-empty-no-people.png`, `M/home/ax5-dark/00-h2-empty-no-people.png`, `M/home/light/12-h18-row-paused.png`.

### P12. Select mode and the bulk bar

**Kind:** changes a UI flow. **Close call** (whether the tab bar hides), with one strong part (one exit).

**Problem.** The Cancel and Log bar floats above the tab bar with rows between; there are two exits (Done and Cancel) (T93; `home-light-1 t8-9`, `contacts-light-1 t4`). At accessibility sizes the capsule clips its wrapped label (T94; `SelectionActionBar.swift:36-58`). The bar paints its own band (T41). With nothing selected the label is near-invisible (T95). The batch-edit subtitle is cut to one line (T96). Selected rows get a heavy gray fill (T84). "RECENT" chips: tracked caps, overlapping avatars, clipped, about 37 pt tall (T97).

**Proposal.**
- (a) The commit is one full-width ink capsule, "Log a connection (3)", in `safeAreaBar(edge: .bottom)`; its label wraps at word breaks and the capsule grows in height.
- (b) Strong: "Done" in the toolbar is the only exit; Cancel leaves the bar.
- (c) Selection shows as an ink check at the 24 pt edge before the stamp, with no row fill.
- (d) With nothing selected the bar says "Select people to log" in `secondaryText` instead of showing a dead button.
- (e) "Recent" in the section-label style; chips with 24 pt stamps, 44 pt tall, scrolling from the 24 pt edge, labels wrap; stacked lines at accessibility sizes.
- (f) The "Editing last batch" subtitle wraps.
- (g) Close call: the tab bar while selecting.

**Options for (g).** 1, keep the tab bar (today): the selection spans Home and Contacts (I6), and people can switch tabs mid-selection; with (a) the commit sits in a system bar above it, so the stacked look goes. 2, hide it: one bar and a cleaner bottom edge, but no moving between Home and Contacts while selecting, which makes the shared selection one-tab in practice. **Recommend 1.**

**Why.** House style (a visible order among actions; minimal chrome); HIG toolbars; I6.

**Size:** M. **Invariant risk:** I5 (context menu and VoiceOver action hidden in select mode), I6 (shared selection; commit Pro-gated), I7 (Forgot someone? re-enters; leaving drops the batch context), I57. **Dependencies:** P1, P4, P6.

**Implementation spec.**
- Files: `MainTabView.swift:59-79`, `SelectionActionBar.swift`, `RecentGroupsSection.swift`, the register row's select column, `HomeView.swift` edit mode.
- Acceptance: Home and Contacts select mode at default and AX5; zero selected; batch edit.
- Motion: the bar arrives with `Motion.quick`; opacity only with Reduce Motion (B10, P36).
- Tests: exit-path tests on `SelectionCoordinator`, if present; confirm every exit still clears `batchEditContext`.

**After render.** States: three selected with recent groups; zero selected; AX5; Contacts select mode. Before: `M/home/light/07-h13-select-mode-recent-groups-selection.png`, `M/home/light/08-h14-select-mode-zero-selected.png`, `M/home/ax5-dark/07-h13-select-mode-recent-groups-selection.png`, `M/contacts/light/03-c5-select-mode-recent-groups-action-bar.png`.

### P13. Fresh start

**Kind:** changes a UI flow only if the presentation changes. **Close call** on presentation; the restyle is visual.

**Problem.** "Welcome Back!" in a centered stack, filled check bullets, a green button and a gray "Not Now" (T110; `home-light-3 t8`). At accessibility sizes the title, body and bullets truncate because nothing scrolls (T111; `home-ax5-dark-3 t8`, `FreshStartPromptView.swift:16-57`). The decorative symbol isn't hidden and "Not Now" has a text-sized target (T112). The gate wants a sheet instead of the full-screen cover (T59; `MainTabView.swift:118`) and a title (T64).

**Proposal.** Restyle in the onboarding column (leading, at most 420 pt, 24 pt margins) inside a `ScrollView`: the New York headline ("Welcome back" or "Feeling behind?"), the body in `secondaryText`, the three facts as plain lines, "Start fresh" as a pinned ink capsule and "Not now" as an ink plain button (44 pt). The decorative glyph is hidden from VoiceOver, or replaced by a small cancelled stamp. The "Start fresh?" confirmation stays.

**Options (presentation).** 1, keep the full-screen cover: dismissing always means tapping "Not now", which starts the 30-day hold deliberately. 2, a large sheet where swipe-down counts as "Not now" and records the hold in `onDismiss`: system-standard, but an accidental swipe starts a 30-day hold. **Recommend 1:** the prompt appears unasked at launch, and an explicit choice protects the hold.

**Why.** House style; HIG Dynamic Type; I19.

**Size:** S. **Invariant risk:** I19 (thresholds, 30-day hold, reset sets `lastTouchAt` with no events). **Dependencies:** P1, P2, P22 (column layout); B2 separately.

**Implementation spec.**
- Files: `UI/Views/Home/FreshStartPromptView.swift`; `MainTabView.swift:118-125` only if option 2.
- Acceptance: overwhelmed and inactive variants at default and AX5, light and dark.
- Tests: `FreshStartDetector` tests unchanged.

**After render.** States: overwhelmed (default); AX5; dark. Before: `M/home/light/27-h37-fresh-start-prompt.png`, `M/home/ax5-dark/27-h37-fresh-start-prompt.png`, `M/home/dark/27-h37-fresh-start-prompt.png`.

## Screens: logging

### P14. The log sheet and the method picker (also Edit connection)

**Kind:** changes a UI flow ("More" methods open a menu instead of a second sheet). **Strong recommendation.**

**Problem.** The sheet never says who is being logged (T103; `home-light-3 t1`). The method picker is four equal tiles with filled glyphs and a nested green box; at accessibility sizes the labels break mid-word ("Tex t", "Cal l") (T104; `home-ax5-dark-3 t1-5`, `TouchMethodPicker.swift:30-35,86-110`). "More" opens a sheet on the sheet (T57; `TouchMethodPicker.swift:36-38`). Labels start small (T22). Notes is labeled only by a faint placeholder and the form fills 40% of a full-height sheet (T105). Nothing shows the 500-character limit (T106). Edit connection shows "Date: Dec 11, 2026" as a caption and its title truncates at AX (T108).

**Proposal.** A header row: a 36 pt stamp and the person's name (Edit connection shows its date, "Dec 11", read-only). Inline title "Log a connection" (Edit: "Edit connection"). Methods: Text, Call and In person as content-sized choices (outline glyph over the word, subheadline), with selection shown by ink glyph and label plus a check, no nested box; "More" is a `Menu` listing FaceTime, Email and Other, and the chosen one shows on that choice as today. From `isAccessibilitySize` the choices become a vertical list of full-width rows (glyph and word on one line). Notes: a visible "Notes" header, the field at least 3 lines, placeholder "What did you talk about?", and from 450 characters a "50 left" line in `secondaryText`. Date, time of day and defaults unchanged. Not proposed: a medium detent (it hides the form at large text).

**Why.** HIG Dynamic Type; house style (the headline states the point; no rows of equal tiles); gate rule flow-one-sheet-at-a-time. Drawback: the three secondary methods read as menu rows, not tiles.

**Size:** M. **Invariant risk:** I2 (six methods; Text and today by default; 500-character cap; a failed save keeps the sheet open with the notes; success feedback after the write), I3 (the date can't be edited), I29 (stored spellings), I59 (the notification action keeps "Log Connection"). **Dependencies:** P1-P4.

**Implementation spec.**
- Files: `UI/Views/PersonDetail/LogTouchModal.swift`, `TouchEditorForm.swift`, `TouchMethodPicker.swift`, `EditTouchModal.swift`, `DS.touchMethodIcon`.
- Acceptance: typical, secondary method chosen, AX5, Edit connection; light and dark.
- Tests: `TouchMethod` and app-enum tests unchanged; add a test for the remaining-count threshold if it lives in a helper.

**After render.** States: typical; FaceTime chosen from More; AX5; Edit connection. Before: `M/home/light/20-h27-log-sheet-typical-form.png`, `M/home/light/21-h29-method-picker-secondary-selected.png`, `M/home/ax5-dark/20-h27-log-sheet-typical-form.png`, `M/persondetail/light/15-p22-edit-connection-sheet.png`.

### P15. The bulk log sheet

**Kind:** visual only.

**Problem.** Chips have red "x" badges with about a 20 pt hit area, names truncate, and at AX5 they read "K… M…" (T98; `home-light-3 t4-5`, `home-ax5-dark-3 t4-5`, `SelectedAvatarChips.swift:38-56`). A batch edit is titled exactly like a new batch (T99; `BulkLogTouchModal.swift:119-121`). The title truncates at AX (T100). The sheet copies the time-of-day and notes fields with its own 500 limit (T101; `BulkLogTouchModal.swift:77-87`).

**Proposal.** Chips: a 24 pt stamp and the first name (wraps to 2 lines), a neutral `xmark` in `secondaryText` with a 44 pt hit area (`contentShape`), labels kept. At accessibility sizes: a vertical list of full names, each with its remove button. Inline title "Log a connection" with the count in the content ("3 people"). A batch edit is titled "Edit this catch-up" and confirms with "Save changes", matching the select bar. Reuse `TouchTimeAndNotesFields` (one 500 limit) and P14's method picker. Default method stays In person.

**Why.** I7 (an edit replaces the batch; the words should say so); HIG 44 pt; DESIGN.md (brick only for past due).

**Size:** M. **Invariant risk:** I2 (bulk default IRL), I6, I7. **Dependencies:** P4, P14.

**Implementation spec.**
- Files: `UI/Views/Bulk/BulkLogTouchModal.swift`, `UI/Views/Shared/SelectedAvatarChips.swift`, `MainTabView` `bulkLogSheet`.
- Acceptance: new batch, batch edit, AX5.
- Tests: `BulkLogTouchUseCase` tests unchanged.

**After render.** States: new batch; batch edit; AX5. Before: `M/home/light/23-h31-bulk-log-new-batch.png`, `M/home/light/24-h32-bulk-log-batch-edit-prefilled.png`, `M/home/ax5-dark/23-h31-bulk-log-new-batch.png`.

### P16. Protect unsaved changes in editor sheets

**Kind:** changes a behavior. **Strong recommendation.**

**Problem.** No editor guards typed input against a swipe-down; Cancel discards without asking (T58; zero `interactiveDismissDisabled` in the target).

**Proposal.** On the log sheet, the bulk sheet, Edit connection, the frequency and group editors and the birthday editor: `.interactiveDismissDisabled(isDirty)`, and when dirty, Cancel shows a `confirmationDialog` with "Discard changes" (destructive) and "Keep editing". Dirty means any field differs from its starting value (on the log sheet, typed notes or a changed method, date or time).

**Why.** HIG (protect user input); gate rule flow-protect-unsaved-sheets. Drawback: one extra tap to throw away typed notes.

**Size:** M. **Invariant risk:** I2 (notes survive a failed save), I3, I6, I9, I10, I14. **Dependencies:** P8.

**Implementation spec.**
- Files: `LogTouchModal.swift`, `BulkLogTouchModal.swift`, `EditTouchModal.swift`, `UI/Views/Settings/CadenceEditorSheet.swift`, `GroupEditorSheet.swift`, `UI/Views/PersonDetail/BirthdayEditorSheet.swift`.
- Acceptance: the discard dialog on the log sheet with notes typed, and on a batch edit.
- Tests: unit tests for each form's dirty rule (extract a small `isDirty` helper per form).

**After render.** States: log sheet with notes and the discard dialog; batch edit with the dialog. Before: `M/home/light/20-h27-log-sheet-typical-form.png`, `M/home/light/24-h32-bulk-log-batch-edit-prefilled.png`.

## Screens: person detail

### P17. Detail title block and status

**Kind:** visual only (every control keeps its action and order).

**Problem.** The header is a centered stack of six lines under a round avatar (T114; `persondetail-light-1 t1-10`, `devices-1 t1-2`). The status is a small red fourth line (T115). "Last talked" sits above it with no method (T116). A never-logged person reads "Not logged yet" and "Overdue by 186 days", and the spec has no past-due variant (T117). The inline title repeats the name (T118; `PersonDetailView.swift:153-154`). Paused says so twice, with a green Resume pill that hyphenates at AX3 (T119). Contact unavailable is an orange card beside red status (T120). On the day the birthday reads "Birthday Dec 15" (T121; `PersonHeroSection.swift:65-67`). Groups are tinted pills at about 2:1 (T122, T6). At AX5 the header fills the first screen (T123).

**Proposal.** A leading title block: the name (New York largeTitle), "Friend, Work. Bi-Weekly." in `secondaryText`, "Goes by Max", the birthday line (`gift`, ink, opens the editor; "Birthday today" and "Birthday tomorrow" on those days). The cancelled stamp trails, top-aligned (64 pt scaled, cap 96); at accessibility sizes it sits above the title. Then the status block: a New York title2 headline ("Your turn." in brick when past due, due today included; "Next due Jan 13."; "Tracking paused."; "Snoozed until Jan 13."), then the body in `secondaryText` ("9 days past due. Last in touch 3 weeks ago, by text."). Never logged and past due: "Your turn." and "186 days past due. Not logged yet.", with no postmark. Paused: one headline and "Resume" as an ink text button (44 pt). Unavailable: "Contact unavailable" with an outline `exclamationmark.triangle` in `secondaryText`, "This contact may have been deleted or merged.", then "Link to Contact" and "Remove" as ink text buttons, Link first. The inline navigation title appears only after the name scrolls away. Edit and More stay trailing.

**Why.** DESIGN.md Person detail; house style (no centered stacks; one place for the eye); I23, I27.

**Size:** L. **Invariant risk:** I4 (quick actions disabled when unavailable), I12 (Resume free, prompt kept), I14, I17, I23, I27 ("Last in touch" from `lastTouchAt` only), I53 (Resume always visible), I57. **Dependencies:** P1-P5.

**Implementation spec.**
- Files: `UI/Views/PersonDetail/PersonHeroSection.swift`, `PersonHeroStatusView.swift`, the status-line builder, `PersonDetailView.swift` (paused and unavailable banners; title).
- Acceptance: the states below at default and AX5, light and dark, on 390 and 440 pt.
- Tests: `PersonHeroStatusLinesTests`, `PersonDetailViewInitialStateTests`.
- Note: the full detail screen previews only in walkthrough mode (`PersonDetailView.init` reads `AppDependencies.shared`); the prototype needs a normal-mode host.

**After render.** States: past due; never logged; paused; contact unavailable. Before: `M/persondetail/light/01-p2-overdue.png`, `M/persondetail/light/06-p7-never-logged.png`, `M/persondetail/light/03-p4-paused.png`, `M/persondetail/light/05-p6-contact-unavailable.png`.

### P18. Detail actions: quick actions and the Log button

**Kind:** visual only.

**Problem.** Quick actions are three equal gray tiles 8 pt apart; "Message" hyphenates at large text (T125; `persondetail-light-2 t5`, `PersonQuickActionsBar.swift:16-22`). With no phone or email, or when unavailable, they fade with no reason (T126). The Log button is a green "Log Connection" (T127). The first history row looks sliced under it (T128), but production already uses `safeAreaBar` on iOS 26 (`PersonDetailModal.swift:107-112`); the renders are preview mode and static.

**Proposal.** Quick actions as ink labels (outline glyph and word, subheadline semibold), sized to content, 28 pt apart, 44 pt targets through a frame and `contentShape`; stacked full width at accessibility sizes (the existing layout switch). When disabled, one `secondaryText` line says why: "No phone number or email in Contacts." or "Contact unavailable." The Log button: a full-width ink capsule "Log a connection" with an `onInk` label, `controlSize(.large)`, no Dynamic Type cap, kept in `safeAreaBar` (drop the fallback after P6). Check the scroll-edge effect on a device, and correct DESIGN.md, which still calls `safeAreaBar` "proposed".

**Why.** House style (no rows of equal tiles); DESIGN.md Layout; HIG 44 pt.

**Size:** M. **Invariant risk:** I4 (actions log on URL acceptance; picker for several numbers; disabled when unavailable), I2, I42 and I59 (notification action title). **Dependencies:** P1, P2, P6.

**Implementation spec.**
- Files: `UI/Views/PersonDetail/PersonQuickActionsBar.swift`, `PersonDetailView.swift:248-263`, `PersonDetailModal.swift:103-113`, `design/DESIGN.md` Layout row "Log button".
- Acceptance: typical, no phone or email, AX5, dark (`onInk`); a device screenshot of the scroll edge.
- Tests: `PersonDetailViewModelMessengerTests` unchanged.

**After render.** States: typical; no phone or email; AX5; dark. Before: `M/persondetail/light/00-p1-typical.png`, `M/persondetail/light/09-p11-no-phone-no-email.png`, `M/persondetail/ax5-dark/10-p14-accessibility-size.png`, `M/persondetail/dark/00-p1-typical.png`.

### P19. "For next time" and the ledger

**Kind:** visual only (notes stay editable in place).

**Problem.** "Notes for next time" is a gray filled box (T129; `persondetail-light-1 t1-5`). In code it is an editable vertical text field (3-6 lines) that scrolls inside (`PersonConversationContextCard.swift:53-65`), so nothing is lost, but it reads as a form field. At 390 pt it pushes History below the fold (T132). History is a green-dot timeline with "Text · Evening" and a trailing date with this year (T130). "No connections yet" is about 1.7:1 (T4).

**Proposal.** "For next time" as a section heading, the block between hairlines on paper with no fill; the note in New York italic after a bold ink "P.S." mark. It stays the same inline text field with the same draft and save behavior, restyled, with the placeholder "What to talk about next time". The ledger: heading "Correspondence"; one line per touch with the date in a 64 pt New York `monospacedDigit()` column ("Nov 21"), then the method and time of day ("Text, evening") and the note below in `secondaryText`; a year heading when the year changes; hairlines between lines. At accessibility sizes the date sits above the entry. A tap opens Edit (as a `Button`, B12); the context menu stays. Empty: "No connections yet" in `secondaryText`.

**Why.** DESIGN.md Layout (Ledger, For next time); house style (no `A · B` strings; cards only for distinct objects).

**Size:** M. **Invariant risk:** I3 (order by day then time of day; edit and delete as today), I57. **Dependencies:** P1, P2, P3, B12.

**Implementation spec.**
- Files: `UI/Views/PersonDetail/PersonConversationContextCard.swift`, `PersonTouchHistorySection.swift`, `TimelineEntryView.swift`.
- Acceptance: the states below at default and AX5.
- Tests: history ordering tests unchanged; `TimelineEntryView` accessibility strings if tested.

**After render.** States: notes empty; notes at the limit; two events across a year change; no touches. Before: `M/persondetail/light/11-p17-notes-empty.png`, `M/persondetail/light/12-p17-notes-at-limit.png`, `M/persondetail/light/13-p19-two-events.png`, `M/persondetail/light/06-p7-never-logged.png`.

### P20. Contact Settings sheet

**Kind:** changes a UI flow (snooze presets move into a menu; editors push inside the sheet; a New group path in the empty group list). **Strong recommendation.**

**Problem.** A hand-built grouped list on white with gray labels and black values, Title Case and tracked-caps headers (T133, T137; `persondetail-light-2 t7-10`, `PersonDetailView.swift:279`). At accessibility sizes label and value stay side by side and break mid-word (T134; `persondetail-ax5-dark-2 t7-10`). Snooze presets are about 24 pt pills; Remove, Clear and Restore defaults are caption buttons (T135; `PersonSettingsSection.swift:213-230,457-464`). The active snooze is purple at 3.7:1 (T9). Locked rows show only a lock (T136). Editors open as sheets on the sheet (T57; `PersonDetailView.swift:288-290`). The frequency picker lists options in green (T138). The group manager is blank with no groups and offers no way to make one (T139). The birthday editor is two rows in a full-height sheet (T140).

**Proposal.** A system `Form` on the grouped background: labels in `text`, values in `secondaryText`, sentence-case headers ("Details", "Tracking and notifications"), `LabeledContent` rows whose value drops under the label at accessibility sizes. Snooze is a `Menu` ("3 days", "1 week", "2 weeks", "Pick a date") with the Pro gate unchanged; an active snooze shows "Until Dec 21" with a full-height "Remove snooze" row in ink. "Clear" for the custom due date and "Restore defaults" become their own rows. Locked rows show "Pro" in `secondaryText` (the lock is a supplement; VoiceOver "Pro feature"). The frequency picker, group manager, date pickers and birthday editor push inside the sheet's `NavigationStack` (`navigationDestination`), not as sheets. Group manager: names in `text` with a small color dot and an ink check; with no groups, "No groups yet." and a "New group" button. Done stays.

**Why.** Gate rule flow-one-sheet-at-a-time; HIG 44 pt and Dynamic Type; DESIGN.md (sheets are system grouped lists). Drawback: a snooze takes one more tap (the menu, then the preset).

**Size:** L. **Invariant risk:** I8 (a cadence change resets the anchor), I10, I11 (snooze is Pro with presets 3, 7 and 14 days or a date from today; removing is free), I13, I14, I36 (mute, custom time, restore defaults), I52, I53 (an active value always shows; clearing is free). **Dependencies:** P1, P2, P3, P8.

**Implementation spec.**
- Files: `UI/Views/PersonDetail/PersonSettingsSection.swift`, `PersonDetailView.swift:265-340,371-410` (sheet and action routing), `CadencePickerSheet.swift`, `GroupManagerSheet.swift`, `BirthdayEditorSheet.swift`.
- Acceptance: the states below at default and AX5.
- Tests: `PersonDetailViewModel` snooze, due-date and pause tests unchanged; check the free-user gating paths (I53).

**After render.** States: typical; free user with an existing snooze; snoozed; AX5. Before: `M/persondetail/light/16-p26-contact-settings.png`, `M/persondetail/light/18-p27-contact-settings-free-user-with-existing-sno.png`, `M/persondetail/light/19-p28-contact-settings-snoozed.png`, `M/persondetail/ax5-dark/16-p26-contact-settings.png`.

### P21. Remove person: keep the confirmation

**Kind:** changes a UI flow only under option 2. **Close call.**

**Problem.** Remove asks for confirmation although an Undo toast restores the person (T55; `PersonDetailView.swift:354-356,366`, `persondetail-light-4 t1`). The gate's fix removes the confirmation. **That conflicts with I17** ("Remove confirms first, then hard-deletes").

**Options.** 1, keep the confirmation, now a `confirmationDialog` from the More menu (P8), plus the Undo toast as today. 2, the gate's fix: Remove acts at once and only the Undo toast protects it; one fewer step, but a mis-tap on a destructive menu item removes a person and all their history with a 5 s window (10 s with VoiceOver) that appears on Home after the sheet closes. **Recommend 1.**

**Why.** I17; HIG (confirm destructive actions whose undo is brief or off-screen).

**Size:** S. **Invariant risk:** I17 (option 2 changes it). **Dependencies:** P8.

**Implementation spec.** Option 1: `PersonDetailView.swift:234-241` (menu) and the `removeConfirm` case move to a dialog. Tests: `PersonRemovalTests` unchanged.

**After render.** States: the More menu; the remove dialog; the Undo toast on Home. Before: `M/persondetail/light/30-p39-removed-toast-with-undo.png`.

## Screens: onboarding

### P22. Onboarding step layout and copy

**Kind:** changes a UI flow (the primary action sits in one place on every step; at accessibility sizes the secondary actions scroll with the text). **Strong recommendation.** Folds in DESIGN question 4.

**Problem.** The stock template: two-tone green glyph heroes, SF titles, gray body (T172; `onboarding-light-1 t1-4`, rebuilt). Descriptions run 3-5 lines against H6's two (T173). On Contacts required the actions sit mid-screen, the primary moves between steps, the links are centered under a leading column, and "Continue without contacts" looks disabled (T174). At accessibility sizes the pinned actions cover the text with no sign that it scrolls, and at AX5 Contacts required shows its hero and buttons before any title (T175; `onboarding-ax5-dark-1 t1-5`, `OnboardingStepLayout.swift:26-61`). The notifications step's "Continue →" has an arrow and its finishing state looks the same as the ready one (T177). The prototype's register sample shows bare numbers (T184).

**Proposal.** One `OnboardingStepLayout` in the hybrid: a leading column (at most 420 pt, 24 pt margins); Welcome's hero is a 72 pt cancelled stamp with the register sample (decorative, "days" under each number); later steps use a smaller stamp consistently; the app name in New York headline semibold, ink; the title in New York largeTitle; the description in SF Pro body, `secondaryText`, two lines at most, using DESIGN.md's H6 table. Actions in `safeAreaBar(edge: .bottom)` so the scroll edge shows there is more. The primary sits at the same bottom position on every step, with secondary actions stacked above it as ink plain buttons. At accessibility sizes the hero hides, only the primary stays pinned, and the secondary actions move into the scroll after the description. "Continue" has no arrow; while finishing, the button shows a disabled state with progress. "Get started" in sentence case (the launch test updates with P3).

**Decision (DESIGN question 4): where the phone and email disclosure goes.** Options: (a) a one-line footnote under the Contacts step's description, "Phone numbers and emails are looked up only when you reach out."; (b) only the system prompt's usage string. Recommend (a): it is a trust point, the system prompt is brief, and the description stays at two lines.

**Why.** H6; DESIGN.md Onboarding; house style (shared edges; other paths visible and quieter, not disabled-looking); HIG Dynamic Type. Drawback: the three Contacts-required choices sit lower on the screen.

**Size:** L. **Invariant risk:** I22 (the outcome: `onboardingCompleted`, tour marked seen; the denied path can finish with zero people or sample data; Limited counts as access), I51 (cap checks), I60 (launch test). **Dependencies:** P1-P4, P6.

**Implementation spec.**
- Files: `UI/Views/Onboarding/OnboardingStepLayout.swift`, `WelcomeView.swift`, `ContactsPermissionView.swift`, `ContactsRequiredView.swift`, `NotificationsPermissionView.swift`, `OnboardingFlowView.swift`.
- Acceptance: two-line descriptions read from the render on iPhone 18 Pro; every step at default and AX5; light and dark.
- Tests: `StayInTouchUITests` ("Get started"); `OnboardingViewModel` tests unchanged.

**After render.** States: Welcome; Contacts permission; Contacts required (denied); Contacts required at AX5. Before: `M/onboarding/light/01-o2-welcome.png`, `M/onboarding/light/00-o1-chrome-progress-bar-and-back-also-o3-contacts.png`, `M/onboarding/light/03-o5-contacts-required-denied-also-o6.png`, `docs/screens/2026-12-15-design-audit/baseline/onboarding-ax5-dark-1.jpg` tile 4.

### P23. Onboarding picker and choice steps

**Kind:** visual only.

**Problem.** On the picker, frequency and last-touch steps, the title-size question is gray and reads as a placeholder; rows are inset cards; selected rows get a heavy gray fill (T180; `onboarding-light-1 t7-10`, `onboarding-light-2 t1,t3-4`, rebuilt). Empty address book and nothing-shared are centered stacks with a small "Skip for Now" and a tiny "Add People" (T176; `onboarding-light-1 t5-6`, `ContactPickerView.swift:66-91`). The glass bottom toolbar floats over the last row in a static render (T181).

**Proposal.** The question as a header in `text`; plain rows on paper with hairlines; a 24 pt stamp per person on the picker; the system edit-mode check in ink with no gray fill. The counter ("4 of 12 free") and Continue stay in the system bottom toolbar. Empty address book and nothing shared use P22's step layout: title ("No one in Contacts yet", "No one shared yet"), the kept copy, a pinned "Continue", and "Add people" as a regular button. Frequency and last-touch steps: the same header and plain rows, menu values in ink. Check on a device that the last row scrolls clear of the toolbar.

**Why.** DESIGN.md (cards only for distinct objects; ink for tappable); house style.

**Size:** M. **Invariant risk:** I15 (seeds), I22, I51 (cap gate and counter). **Dependencies:** P1, P2, P4, P22.

**Implementation spec.**
- Files: `UI/Views/Onboarding/ContactPickerView.swift`, `OnboardingChoiceList.swift`, `CadenceAssignmentView.swift`, `LastTouchSeedingView.swift`.
- Acceptance: the states below at default and AX5.
- Tests: none pinned.

**After render.** States: picker with 4 selected; free cap notice; empty address book; frequency step. Before: `M/onboarding/light/07-o11-picker-100-contacts.png`, `M/onboarding/light/09-o13-picker-free-cap-notice.png`, `M/onboarding/light/04-o8-picker-empty-address-book.png`, `M/onboarding/light/12-o16-frequency-step-12-people-with-long-name.png`.

## Screens: paywall

### P24. Paywall

**Kind:** changes a UI flow at accessibility sizes (the purchase block is pinned instead of scrolling). **Close call** on that part; the rest is visual.

**Problem.** Green CTA and bullets (T141; `paywall-light-1 t2`, rebuilt). "Unlocking Pro..." sits in a near-invisible disabled capsule; loading, purchasing and restoring are a spinner alone (T145). Status messages are centered inside a leading page (T146). The margin is about 20 pt against onboarding's 24, and the button is taller (T147). Five gray blocks compete between headline and button (T148). At AX5 the purchase block is a screen below the headline, by design (T149; `PaywallView.swift:43-47`). The footer paints its own background (T41). No navigation title for VoiceOver (T64). Earlier PW3 and PW5 findings were artifacts and are dropped (T142-T144).

**Proposal.** Ink CTA with an `onInk` label; outline feature symbols in `secondaryText`; 24 pt margins and onboarding's capsule size. One leading status slot directly above the price button in `secondaryText`, announced to VoiceOver (B8). Progress states show words beside the spinner in readable `secondaryText` ("Unlocking Pro", "Restoring purchases"). The two closing paragraphs become one line ("No ads, no account, no cloud.") under the bullets; the headline and the "and I won't" voice stay. Footer in `safeAreaBar`. A navigation title for VoiceOver with the hero still the visible heading. `Button(role: .close)` after P6.

**Options (accessibility sizes).** 1, keep the footer scrolling with the content (today): the button never squeezes, but at AX5 the price and any status ("Waiting for approval") are a screen away. 2, keep price, the one-time line and Restore pinned in `safeAreaBar`, letting the bar grow in height: always reachable, but it takes about a third of the screen and the feature list scrolls in less room. **Recommend 2:** Ask to Buy's pending message must be seen (I54), and the bar grows rather than squeezes.

**Why.** DESIGN.md (paywall: system background, ink tint); house style (the main path is obvious); I54.

**Size:** M. **Invariant risk:** I54 (purchase at the StoreKit price, Restore, pending state, closes when Pro), I47 and I49 (paywall entry points). **Dependencies:** P1, P2, P6, B8.

**Implementation spec.**
- Files: `UI/Views/Paywall/PaywallView.swift`.
- Acceptance: the states below; PW5 messages at default and AX5.
- Tests: `PurchaseManager` tests unchanged.

**After render.** States: price loaded; waiting for approval; unlocking; AX5 price loaded. Before (rebuilt sheet tiles in `docs/screens/2026-12-15-design-audit/baseline/`): `paywall-light-1.jpg` tiles 2, 6 and 5; `paywall-ax5-dark-1.jpg` tile 2.

## Screens: Settings

### P25. Settings restyle: root, Notifications, Data & Privacy, Import

**Kind:** visual only.

**Problem.** Notifications labels and glyphs are orange at 2.2:1, the picker value blue, green elsewhere (T150, T5; `settings-light-1 t5-8`). Data & Privacy opens with a green "backed up" tile and a seven-line footnote (T152). Import Preview and Import Complete are traffic-light lists that say "activities" (T153). Large titles truncate at accessibility sizes on pushed editors and sheets (T155).

**Proposal.** Labels in `text`, ink only on tappable values and toggles. Data & Privacy: the green tile becomes a one-line footer under Export; each footnote is one sentence ("Exports save to Files." and "Analytics never include names."). Import Preview: counts in `text` with outline symbols, one brick line only for "3 invalid entries will be skipped", "connections" for touch events. Import Complete: names in `text`. The import banner becomes a toast (P7). Pushed editors and sheets use inline titles. Icons per P34. Settings stays a system grouped list.

**Why.** House style (no traffic-light rows, no green "all good" tiles; verbosity is never design); WCAG 1.4.3.

**Size:** M. **Invariant risk:** I21, I39, I40, I41, I55 (no setting changes). **Dependencies:** P1-P3, P7, P34.

**Implementation spec.**
- Files: `UI/Views/Settings/SettingsView.swift`, `NotificationSettingsView.swift`, `DataSettingsView.swift`, `ImportPreviewView.swift`, `PostImportMatchView.swift`, `SettingsLayout.swift`.
- Acceptance: the states below at default and AX5.
- Tests: none pinned.

**After render.** States: root (free); Notifications; Data & Privacy; Import Preview. Before: `M/settings/light/00-s1-typical-free.png`, `M/settings/light/04-s13-notifications-typical.png`, `M/settings/light/08-s20-data-typical-free.png`, `M/settings/light/10-s24-import-preview-new-and-updated.png`.

### P26. Settings: "Reset last contact dates" gets its own section

**Kind:** changes a UI flow (a row moves). **Strong recommendation.**

**Problem.** The People group mixes four destinations with two one-shot actions, and "Reset last contact dates…", which rewrites every person's last touch, sits flush among navigation rows (T154; `settings-light-1 t1-4`).

**Proposal.** People keeps "Add from Contacts" first, then Frequencies, Groups, Paused and Snoozed. "Reset last contact dates…" moves to its own section after People, with a one-line footer saying what it does. Its confirmation stays.

**Why.** HIG (set destructive actions apart); house style (a visible order among actions). Drawback: none beyond habit.

**Size:** S. **Invariant risk:** I19 (reset sets `lastTouchAt` for every tracked person, paused included, with no events), I52 (Paused and Snoozed lists are Pro). **Dependencies:** P25.

**Implementation spec.** Files: `UI/Views/Settings/SettingsView.swift` (People section). Acceptance: root free and Pro. Tests: none pinned.

**After render.** States: root free; root Pro. Before: `M/settings/light/00-s1-typical-free.png`, `M/settings/light/01-s2-people-section-pro.png`.

### P27. Keep the in-app Appearance setting

**Kind:** changes a behavior only under option 2. **Close call.**

**Problem.** The gate fails the in-app Appearance picker and the root `preferredColorScheme` as duplicating the system setting (T63; `SettingsView.swift:275-285`, `ContentView.swift:43,70-74`).

**Options.** 1, keep it (today): people who want the app light or dark regardless of the system keep that choice, and the widget follows it (`KeepInTouchWidget.swift:122-160`). 2, remove the row and the root override: one setting fewer; `theme` stays in the schema (I28, I29, I32) but is no longer read, and anyone who chose Light or Dark silently moves to System. **Recommend 1:** removing a working preference costs existing users and buys only rule compliance; ink and paper work in both modes.

**Size:** S. **Invariant risk:** I29 (Theme spellings), I32 (default System). **Dependencies:** none.

**Implementation spec.** Option 1: no change. Option 2: `SettingsView.swift:275-285`, `ContentView.swift:43,70-74`, `KeepInTouchWidget.swift:122-160`.

**After render.** None under option 1. Under option 2: the Settings root without the row. Before: `M/settings/light/00-s1-typical-free.png`.

### P28. Manage lists: Frequencies, Groups, Paused, Snoozed

**Kind:** changes a UI flow (Edit and bulk actions hide while a list is empty; New group in the empty Groups list). **Strong recommendation.**

**Problem.** Every seeded frequency shows "Default" (T159, B4). Meta reads "Every 7 days • 2 contacts" (T28, T27). Add controls disagree and two are unlabeled (T160, T161, B11). On Manage Groups the name is a tiny tinted chip and the count is the main text (T162). Paused, Snoozed and Manage Groups have no empty state, and the disabled bulk bar stays (T163; `settings-light-3 t10`, `settings-light-4 t2`). Paused and Snoozed rows repeat the title, show this year and say "Un-snooze All" (T164). Trailing details break words at AX5 (T165). The resume date sheet has no title (T64).

**Proposal.** Frequencies: the name, then "Every 7 days, 2 people" in `secondaryText`; "Default" only on the cadence the app uses as default (B4); delete rules unchanged. One add pattern: a toolbar `Button("Add frequency", systemImage: "plus")` and "Add group". Groups: the name as the row title in `text` with a small color dot, the count in `secondaryText`. Empty states with `ContentUnavailableView`: "No one is paused.", "No one is snoozed.", "No groups yet." with a "New group" button; Edit and the bottom bulk bar hide while a list is empty. Paused and Snoozed rows drop the repeated caption, show "until Dec 20", and say "Remove all snoozes". The resume date sheet is titled "Last connection". At accessibility sizes trailing details drop under the name.

**Why.** House style (no `A · B` strings; hierarchy from size); HIG empty states; gate rule state-designed-empty-states. Drawback: none; the hidden controls do nothing on an empty list.

**Size:** M. **Invariant risk:** I9 (the default can't be deleted; "Make default" clears the others), I10, I11, I12, I52, I53. **Dependencies:** P1, P3, P8, B4, B11.

**Implementation spec.**
- Files: `UI/Views/Settings/ManageCadencesView.swift`, `ManageGroupsView.swift`, `PausedContactsView.swift`, `SnoozedContactsView.swift`.
- Acceptance: the states below at default and AX5.
- Tests: `ManageCadencesViewModel` tests unchanged; B4's test.

**After render.** States: Frequencies list; Groups list; Paused empty; Snoozed with rows. Before: `M/settings/light/14-s26-frequencies-list-pro.png`, `M/settings/light/21-s31-groups-list.png`, `M/settings/light/29-s35-paused-contacts-empty.png`, `M/settings/light/30-s36-snoozed-contacts.png`.

### P29. Stats and insights

**Kind:** visual only.

**Problem.** Traffic-light bars, a green "Ahead" at 2.22:1, a six-color donut with filled glyphs, equal cards, and a near-invisible disabled Quarterly card (T166, T5, T235; `settings-light-4 t3-10`). Copy: em dashes, "Biweekly", "cadences", "Insights" against "Stats & insights", "Performance vs Intent" (T26). Labels break at AX5 (T165).

**Proposal.** One list, no cards: per cadence the name, an ink bar on a neutral track with a hairline target mark, the percentage in tabular digits and a word ("On pace", "Behind") in `text`, with no status color (DESIGN.md keeps brick for past-due lines). The donut becomes a ranked bar list of method words in ink. The disabled Quarterly row explains itself in a readable footer. Title "Stats & insights", matching the row; plain copy. At accessibility sizes labels sit under the bars.

**Why.** House style (no traffic lights; color tells you how to read a chart); DESIGN.md Color.

**Size:** M. **Invariant risk:** I52 (Pro gate). **Dependencies:** P1-P3.

**Implementation spec.**
- Files: `UI/Views/Settings/StatsView.swift`, `CadencePerformanceChart.swift`, `MethodBreakdownChart.swift`.
- Acceptance: the states below at default and AX5.
- Tests: Stats view-model tests unchanged.

**After render.** States: 30 days; 90 days; method breakdown; AX5. Before: `M/settings/light/32-s37-stats-30-days.png`, `M/settings/light/33-s37-stats-90-days.png`, `M/settings/light/38-s40-method-breakdown-chart-donut.png`, `M/settings/ax5-dark/32-s37-stats-30-days.png`.

## Screens: Contacts

### P30. Contacts tab and the contact pickers

**Kind:** changes a UI flow (the empty Contacts tab gains "Add from Contacts"; search hides while empty). **Strong recommendation.**

**Problem.** Rows are a stock list with round avatars and trailing status (T167; `contacts-light-1 t2-3`). The empty state says "Import contacts from Settings" with no button, over a live search field (T168). The A-Z index is a custom view with 24 x 18 pt targets that overflows and crowds text at accessibility sizes (T40, T233; `SectionIndexView.swift:15-30`). Section letters are tiny (T169). Long names truncate (T76). Long-press select is a `simultaneousGesture` on a Button (T170). The Add Contacts picker hand-rolls its search field (T171; `NewContactsPickerView.swift:49-52`).

**Proposal.** Rows use P10's register row on paper; paused people read "Paused" (I12). Section letters in the section-label style. The system section index (`sectionIndexLabel`, `listSectionIndexVisibility`, iOS 26, checked in the 27.2 SDK) replaces `SectionIndexView` on Contacts and the Add Contacts picker, hidden when there is one section. The empty state is Home's (headline, line, "Add from Contacts"), and search hides while the list is empty. Long press keeps entering select mode, plus an accessibility action "Select". The Add Contacts picker uses `.searchable`.

**Why.** DESIGN.md (one register for Home and Contacts); HIG (system search and index); house style (the main path is obvious). Drawback: none.

**Size:** L. **Invariant risk:** I6, I12, I15 (this adds a fourth Add-from-Contacts entry point beside onboarding, Settings and Home's empty state; I15's list grows), I18 (Contacts search on name and nickname; A-Z with "#"; paused included), I51 (cap gate on every add path). **Dependencies:** P4, P6, P10.

**Implementation spec.**
- Files: `UI/Views/Contacts/ContactsListView.swift`, its view model, `UI/Views/Components/SectionIndexView.swift` (delete), `UI/Views/Settings/NewContactsPickerView.swift`.
- Acceptance: the states below at default, AX3 and AX5.
- Tests: `ContactsListViewModel` section tests unchanged.

**After render.** States: 100 people with the index; empty; AX3 with the index; select mode. Before: `M/contacts/light/01-c3-typical-100-people-a-z-index.png`, `M/contacts/light/00-c1-empty-no-people-also-c5-select-disabled-c9.png`, `M/contacts/ax3-light/06-c7-dynamic-type-accessibility3-index-scrubber.png`, `M/contacts/light/03-c5-select-mode-recent-groups-action-bar.png`.

---

## Widgets and system surfaces

### P31. Home Screen and Lock Screen widgets

**Kind:** visual only (I46's data and options untouched). Folds in DESIGN question 6, part 2.

**Problem.** Small Overdue leads with a big red count and floats "overdue" (T185; `widget-light-1 t1,t9`). Status rings on avatars (T186). Medium has 10 pt tracked-caps cadence chips in tinted text and an `A · B` header (T187, T21). Due words differ between sizes ("5d overdue") (T188). Caught up uses a green filled `hand.wave`; empty states mix three glyph styles (T189, T190). Small Birthday doesn't say when; "Upcoming Birthdays" in Title Case (T191). The two small widgets use different skeletons (T192). The locked placeholder never names the widget (T193). The dark override is pure black (T195). Widgets clip from AX3 up (T196). White initials fail on every palette color (T36). Home Screen widgets ignore the rendering mode (T197) and rows aren't combined for VoiceOver (T198). Lock Screen (now rendered): "2 overdue · Kate next" and "Kate / 5 overdue · 2 more" (T199; `widget-light-2 t6-9`, rebuilt).

**Proposal.** Paper background through `containerBackground` in both theme paths (shared tokens). The rows are the content: small up to 2, medium up to 3. A row: a 28 pt stamp, the name on one line (the nickname when the full name won't fit, using the existing `smallWidgetName`), and the due words from one phrase set ("Your turn, 5 days past due", "Due tomorrow"), brick only on past-due words. No count, header meta, chips or rings. Caught up: "All caught up." in `text` and "No one needs a nudge today." in `secondaryText`, leading, no glyph (I27 conditions unchanged). Birthday widget on the same skeleton: "Birthday in 3 days" or "Birthday today", outline `birthday.cake`, day words under names on the medium, "Birthdays" in sentence case. Locked placeholder: "Birthdays" headline, "With Pro", an outline lock; the tap still opens the paywall. In accented and vibrant modes the words carry status and the name and stamp zones are `widgetAccentable()`. Each row is one accessibility element with an explicit label. At accessibility sizes: 2 rows, no header, no second sentence on small. Lock Screen keeps its structure and the ring's filled fraction (I57); only the words change ("2 past due, Kate next"). Text at 11 pt or larger. DESIGN.md records the theme override as the one forced-scheme exception.

**Decision (DESIGN question 6, part 2): widget type.** Options: (a) New York names (headline) with SF Pro footnote due words; (b) SF Pro throughout. Recommend (a): the name carries the letter-book voice, and New York is a system face with no bundle cost.

**Why.** DESIGN.md widgets table; house style; WCAG; WidgetKit rendering modes.

**Size:** L. **Invariant risk:** I46 (frozen, "Group" option included; filed separately), I47, I48, I49 (one person opens that person; several open the overview), I57, I27, I33 (no sample people). **Dependencies:** P1 (`Shared/` tokens), P2, P3, P4 (`StampView` in `Shared/`).

**Implementation spec.**
- Files: `KeepInTouchWidget/KeepInTouchWidget.swift`, `BirthdayWidget.swift`, `OverdueLockScreenWidget.swift`, `WidgetAvatarView.swift` (retire), `WidgetUpsellView.swift`, the widget colorsets; string helpers in `Shared/WidgetDataProvider.swift` only.
- Acceptance: each family and state in light, dark, tinted and clear, at default and AX3; Lock Screen on the lock background.
- Tests: `WidgetDataProviderTests`, `AccessoryWidgetLogicTests` ("All caught up" stays); update any test on "5d overdue".

**After render.** States: small Overdue; medium typical; small caught up; medium Birthday; tinted. Before (sheet tiles in `docs/screens/2026-12-15-design-audit/baseline/`): `widget-light-1.jpg` tiles 1, 6 and 4; `widget-light-2.jpg` tile 4 (rebuilt).

### P32. The walkthrough card

**Kind:** visual only.

**Problem.** A centered stack titled "Reach out" with "folks", gray on gray, and a green "Got it" (T200; `system-light-1 t1`). The card is placed from a fixed 110 pt half-height and capped at 320 pt wide, so at accessibility sizes it is narrow and tall and can overlap its target or the safe area; the whole overlay ignores the safe area (T201, T65; `WalkthroughOverlayView.swift:20,37,68-80`, `WalkthroughStepCard.swift:59`). "Skip tour" has a text-sized target and the progress bar is hand-built (T202).

**Proposal.** A paper card: a leading New York title, the body in `secondaryText` (checked on the card's surface), an ink "Got it" capsule and an ink "Skip tour" at 44 pt. Step titles use the new section names ("Your turn") and plain words. Measure the card's height (`onGeometryChange`) instead of the 110 pt constant; only the dim cutout ignores the safe area. At accessibility sizes the card spans the margins and anchors to the top or bottom half away from its target. `ProgressView(value:)` with the value "Step 2 of 14". Reduce Motion per B10. The tour stays reachable only from Settings (#402).

**Why.** House style; HIG Dynamic Type and 44 pt; gate rule layout-bleed-backgrounds.

**Size:** M. **Invariant risk:** I22 (the tour is marked seen after onboarding), I57 (VoiceOver Continue and Skip actions). **Dependencies:** P1-P3, B10.

**Implementation spec.**
- Files: `UI/Views/Tutorial/WalkthroughOverlayView.swift`, `WalkthroughStepCard.swift`, `WalkthroughStep.swift`.
- Acceptance: welcome step; a Home step with its spotlight (needs a host behind it); AX5.
- Tests: walkthrough coordinator tests unchanged.

**After render.** States: welcome; a Home section step over Home; AX5. Before: `M/system/light/00-x21-walkthrough-step-card.png`, `M/system/ax5-dark/00-x21-walkthrough-step-card.png`.

---

## Notification wording

### P33. Notification templates

**Kind:** visual only (copy; every identifier unchanged).

**Problem.** Em dashes (T206), emoji, exclamation marks and Title Case in birthday titles and bodies (T207), long jokey leap-day lines of 90-130 characters (T208), and reminder lines that claim what isn't known or lean on guilt ("would love to hear from you", "Don't let a friendship slip away"), with "overdue" in titles (T209). Source: `design/audits/2026-12-15-critique/notification-wording.md`.

**Proposal.** Plain, short, true, in DESIGN.md's words.
- Daily titles: "Due today", "Your turn", "Coming up". Combined "Your connections today" and digest "Your week in touch" stay.
- Single bodies (two or three variants): "Your turn with %@.", "Time to catch up with %@.", "Say hi to %@." Multi: "%d people are due, including %@."
- Hide-names: "Someone is due for a hello.", "Your turn with someone."; multi "%d people are due."
- Birthday titles "Birthday today", "Birthdays today". Body "%@'s birthday is today."; hidden "Someone's birthday is today."; grouped "A and B have birthdays today." and "A, B and 2 others have birthdays today." (plurals per B5).
- Leap day: "%@'s birthday is Feb 29. Today stands in for it this year."; hidden "A Feb 29 birthday is observed today."
- No emoji, no "!", no em dashes, bodies under about 80 characters. The action title "Log Connection", categories, request ids, threads and userInfo keys and values do not change.

**Why.** DESIGN.md Voice; the invariants list notification wording as open; HIG (short notifications).

**Size:** S. **Invariant risk:** I37 (ids and grouping), I40, I41 (every body has a nameless template when names are hidden), I42, I59. **Dependencies:** P3, B5.

**Implementation spec.**
- Files: `Notifications/NotificationScheduler.swift:17-69,363,410,618-684,699-705`.
- Acceptance: an old-and-new string table in the PR; a device lock-screen screenshot of the longest line.
- Tests: `NotificationSchedulerTests` (it asserts "Birthday Today" and the hide-names templates, I41 at `:406-446,700,856`).

**After render.** Not a render: the string table, and one lock-screen banner on a device. Before: `design/audits/2026-12-15-critique/notification-wording.md`.

---

## Iconography and the app icon

### P34. SF Symbols pass

**Kind:** visual only.

**Problem.** Filled glyphs across the app: method glyphs, `exclamationmark.triangle.fill`, `checkmark.circle.fill`, `birthday.cake.fill`, `hand.wave.fill`, `plus.circle.fill`, `gearshape.fill` (T212). The filter is a circle in a circle that turns filled when active (T89, T69). Settings icons mix weights and widths (T151). Widget glyphs are filled and mixed (T190).

**Proposal.** `UI/Symbols.swift` names every symbol used on two or more screens. Outline glyphs at regular weight matched to the label's text style; ink when tappable, `secondaryText` when informational. Retire the filled set above (including `DS.touchMethodIcon`'s fills). Filter: `line.3.horizontal.decrease`, with the active state as a small count badge plus an accessibility value. Settings icons in a fixed-width column at one weight (`person.2` for Groups). The tab bar keeps the system's filled selected state; DESIGN.md gains a line exempting system tab items.

**Why.** DESIGN.md Iconography; house style (outline, one weight, optical alignment).

**Size:** M. **Invariant risk:** I57 (labels; status never by a glyph alone). **Dependencies:** P1.

**Implementation spec.**
- Files: `UI/Symbols.swift`, `UI/DesignSystem.swift` (`touchMethodIcon`), `UI/Views/Settings/SettingsLayout.swift`, the Home toolbar, the widgets.
- Acceptance: the states below in light and dark.
- Tests: any test asserting `touchMethodIcon` names.

**After render.** States: Home toolbar with the filter off and on; Settings root icons; method picker glyphs. Before: `M/home/light/03-h6-typical.png`, `M/home/light/06-h11-filter-active-frequency-and-group.png`, `M/settings/light/00-s1-typical-free.png`, `M/home/light/20-h27-log-sheet-typical-form.png`.

### P35. The app icon (H5)

**Kind:** visual only.

**Problem.** Today's icon is interlocking rings in green and cream (T213; `hy t10`). The chosen envelope on navy may read close to Apple Mail at home-screen size (T214; `hy t9`).

**Proposal.** An Icon Composer `.icon` at `StayInTouch/StayInTouch/AppIcon.icon`, replacing `AppIcon.appiconset`, built to DESIGN.md's H5 geometry: an ink background and two flat cream layers (the envelope and the tick), no baked gradients or shadows; dark variant cream on #0E1014; tinted and clear left to the system. Validate with the `compose-app-icon` skill. Brad judges the glass on a device, beside Mail on the home screen; if the two read alike, the tick gets more weight or a postmark ring joins the mark (issue #389).

**Why.** H5; DESIGN.md App icon.

**Size:** M. **Invariant risk:** none (bundle ids unchanged, I59). **Dependencies:** none. App Store screenshots (#65) depend on it.

**Implementation spec.** Files: `AppIcon.icon`, the project's app-icon build setting. Acceptance: renders at 60, 120 and 1024 pt in default, dark, tinted and clear; a device home-screen photo next to Mail.

**After render.** States: default, dark, tinted; on a home screen beside Mail. Before: `docs/screens/2026-12-15-design-audit/hybrid/icon-letterbook-tick.png` and `hy t10` (today's rings).

---

## Motion

### P36. Motion tokens and Reduce Motion

**Kind:** visual only.

**Problem.** Ease curves and bare durations on moving views instead of bounce-0 springs (T217). Missing Reduce Motion paths (T215, T216, shipping now as B10). The onboarding finish waits on `Task.sleep` (T218; `OnboardingViewModel.swift:569-572`). Onboarding steps push, while motion.md says cross-fade, and the progress bar rides each page so two show mid-push (T219; `OnboardingFlowView.swift:77-80`). motion.md says the onboarding-to-Home switch is 0.3 s ease-in-out, but the code uses `MotionPolicy`'s 0.2 s ease-out (T204; `ContentView.swift:30-31`). System sheets take the same time with Reduce Motion on (T224, keep stock).

**Proposal.** The `Motion` enum from motion.md in `UI/Motion.swift` (`quick` smooth 0.25, `standard` smooth 0.3, `sheet` smooth 0.35, `postmark` spring 0.3 bounce 0, `fade` ease-out 0.2); `MotionPolicy` and `.motion(value:)` wrap the tokens; `DS.Motion` retires. Every raw curve moves to a token, and edge moves become opacity under Reduce Motion. The onboarding finish uses `withAnimation(Motion.standard, completionCriteria: .logicallyComplete) { … } completion: { isOnboardingCompleted = true }`. One onboarding progress bar sits outside the pushed pages and fills in place with `Motion.quick`. motion.md gets three corrections: onboarding steps push, the onboarding-to-Home switch timing, and system sheets keep their timing under Reduce Motion.

**Why.** motion.md rules 2-4 and 10; house style "always respect reduced motion".

**Size:** M. **Invariant risk:** I22 (the completion flag is still set), I57. **Dependencies:** B10 ships first.

**Implementation spec.**
- Files: `UI/Motion.swift`, `UI/DesignSystem.swift` (`DS.Motion`), the toast (P7), `MainTabView.swift:67-70`, `PersonSettingsSection.swift:31,46,59`, `StatsView.swift:29`, `WalkthroughOverlayView.swift:31`, `WalkthroughStepCard.swift:77`, `NewContactsPickerView.swift:71`, `ContactsListView.swift:162`, `PersonDetailView.swift:147`, `ContentView.swift:31-32`, `OnboardingViewModel.swift:567-573`, `OnboardingFlowView.swift`, `design/motion.md`.
- Acceptance: rule 12 recordings (start, middle, end; a mid-transition tap; Reduce Motion) for the toast, the select bar and an onboarding push.
- Tests: `OnboardingViewModel` completion tests that wait on the sleep.

**After render.** Recordings, not stills: toast in and out with and without Reduce Motion; an onboarding push with one bar. Before: `/private/tmp/claude-501/s/907370551534/scratchpad/renders/g3/toast-in.png`, `toast-in-rm.png`, `onb-progress.png`.

### P37. The signature moment: the postmark lands (H4)

**Kind:** visual only (motion and feedback; decided in H4).

**Problem.** Logging from detail ends with a text change and a success haptic; the new history row just appears (T223; `S/log-detail-3 t2-3`). The status morph plays partly under the closing sheet (T222). The success haptic fires after the save (T227; `PersonDetailView.swift:302-310`) and H4 replaces it.

**Proposal.** motion.md's table: when a save succeeds, mark a landing as pending and start it from the log sheet's `onDismiss`. The new postmark goes from scale 1.25, opacity 0, -14 degrees, offset up and leading by 0.15 x its size, to scale 1, opacity 1, -9 degrees, no offset, with `Motion.postmark`; the old one fades underneath. `.sensoryFeedback(.impact(weight: .medium), trigger:)` fires at `.logicallyComplete` and replaces `Haptics.success()` in this path, so one log gives one haptic. Reduce Motion: a `Motion.fade` cross-fade, haptic kept. Undo or delete of the latest touch fades back. The status lines' `numericText` change starts from the same `onDismiss`. Not for quick actions, bulk, the Home swipe, Siri, the notification action or widgets.

**Why.** H4; motion.md rules 1, 9 and 10.

**Size:** M. **Invariant risk:** I2 (feedback only after a successful write; a failed save keeps the sheet open), I3, I4. **Dependencies:** P4, P5, P36.

**Implementation spec.**
- Files: `PersonDetailView.swift` (log sheet `onDismiss`, line 308), the postmark host in the title block (P17).
- Acceptance: rule 12 recordings, including a tap during the landing and a Reduce Motion pass.
- Tests: a unit test that the landing trigger changes only after a successful save; the haptic is checked on a device.

**After render.** Frames at start, contact and settle in light and dark; a Reduce Motion cross-fade strip. Before: `/private/tmp/claude-501/s/907370551534/scratchpad/renders/r2/flows/strips/log-detail-3.png`, `log-detail-rm-3.png`.

### P38. Home log continuity

**Kind:** visual only (the write, toast and haptic keep their timing; only the visible list update waits).

**Problem.** Logging from Home removes the row and changes "5 people" to "4 people" while the log sheet still covers the list, so the user never sees where the person went (T220; `G/row-leave f5-6`, `G/headline`). The headline count snaps (T23). After a swipe-log, the next row shows as a detached rounded block for 2-3 frames and its hairline pops in (T221; `G/seam t2-6`; cause suspected: the swipe state carries over).

**Proposal.** Keep the save and its feedback at save time (I2), but apply the visible list update after the sheet's `onDismiss` with `Motion.quick`, so the row is seen moving between sections and the days number changes in place. The headline count uses `.contentTransition(.numericText())` with `monospacedDigit()`. Close the swipe before the row moves. Reduce Motion: a fade.

**Why.** motion.md rules 1 and 7 and its "Log from Home" row; house style "nothing should jump".

**Size:** M. **Invariant risk:** I1, I2, I5, I26. **Dependencies:** P10, P36.

**Implementation spec.**
- Files: `HomeView.swift`, `MainTabView.swift` (the log sheet from Home), `HomeViewModel` (a pending-reload flag).
- Acceptance: a frame strip of swipe, sheet closing, row moving and count changing, with and without Reduce Motion; the seam is gone.
- Tests: `HomeViewModel` reload tests.

**After render.** Frame strips (swipe to settled), with and without Reduce Motion. Before: `/private/tmp/claude-501/s/907370551534/scratchpad/renders/g3/row-leave.png`, `seam.png`, `headline.png`.

### P39. Haptics

**Kind:** visual only (feedback).

**Problem.** No error haptic anywhere (`Haptics.error` exists and is never called) and no success haptic on import (T225). Contacts' select tap uses a light impact while Home uses a selection haptic (T102).

**Proposal.** `.sensoryFeedback(.error, trigger:)` where failure UI appears (the error toast, "Couldn't save" on the log and bulk sheets, "Import Failed"); `.success` on import completion; one `.selection` haptic for select taps on both tabs (Contacts drops `Haptics.light()` in `toggleWithHaptic`). B6 moves the quick-action haptic after the save.

**Why.** motion.md rule 9; HIG (haptics for significant outcomes, no doubling).

**Size:** S. **Invariant risk:** I2 (success only after the write). **Dependencies:** B6, B13.

**Implementation spec.**
- Files: `UI/State/SelectionCoordinator.swift:56-59`, `ContactsListView.swift:114`, the toast (P7), `LogTouchModal.swift:53`, `BulkLogTouchModal.swift:111`, `DataSettingsView.swift:105-110`.
- Acceptance: a device check (haptics don't show on video).
- Tests: unit tests on the trigger values.

**After render.** None (haptics). A device note in the PR.

---

## Bugs

Not proposals: defects worth fixing before or apart from the redesign. Each needs Brad's OK before filing. I44 and I46 are excluded (filed separately). Bug-class findings that a proposal fixes stay in that proposal (white on the dark green in P1, widget initials in P31, layout cages in P7, P11-P15, P20, P22, the seam glitch in P38).

| # | Bug | Evidence | Status | Fix direction |
|---|---|---|---|---|
| B1 | `-uiTesting` splits the app across two stores. `ContentView` reads `tutorialCompleted` from the injected in-memory stack, which has no AppSettings row (`shouldSeedDefaults: false`), while `OnboardingViewModel()` and `HomeViewModel()` default to the on-disk `CoreDataStack.shared`. So UI-test runs show the tour after onboarding and write the real store. Production is unaffected: both paths share one store. | `App/StayInTouchApp.swift:32-35,50`; `UI/Views/ContentView.swift:11,16,66-67`; `UI/ViewModels/OnboardingViewModel.swift:106,551-563`; `UI/ViewModels/HomeViewModel.swift:77-80`; `UI/Views/MainTabView.swift:9`; flow recording `S/onboarding-6 t3` | Reproduced on video; cause traced in code | Build both view models from `\.dependencies` (or seed defaults in the in-memory stack) |
| B2 | A failed fresh start closes as if it worked and still records the 30-day hold. | `UI/ViewModels/HomeViewModel.swift:318-326` | Confirmed in code | Report the error (error toast) and record the dismissal only on success |
| B3 | When everyone tracked is paused, Home says "No people yet" (I27 over-claim). | `home-light-2 t3`; `UI/Views/Home/HomeView.swift:103-105,285-307` | Reproduced in render and code | A paused-only branch: "Everyone is paused." (styling in P11) |
| B4 | All four seeded frequencies show "Default": the seeder sets `isDefault` on each, and the list badges every one. | `settings-light-2 t5-6`; `Data/CoreData/DefaultDataSeeder.swift:62`; `UI/Views/Settings/ManageCadencesView.swift:32-33` | Reproduced in render and code | Badge only the cadence the app uses as its default (the first `isDefault` in sort order); leave the data alone (I9, I28) |
| B5 | Plurals: "1 contacts" on Manage Groups and Manage Frequencies; "N other(s)" in grouped birthday notifications. | `settings-light-3 t2`; `ManageGroupsView.swift:27`; `ManageCadencesView.swift:43`; `Notifications/NotificationScheduler.swift:669-684` | Reproduced in render and code | Inflected strings (`^[\(n) contact](inflect: true)` or String Catalog plurals) |
| B6 | The quick-action haptic fires before the save, so a failed save still buzzes (I2). | `UI/Views/PersonDetail/PersonDetailView.swift:544-553` | Confirmed in code | Move `Haptics.light()` after the `guard let touch` |
| B7 | The error toast's dismiss button has no accessibility label; VoiceOver reads "xmark". | `Utilities/Views/ErrorToast.swift:63-68` | Confirmed in code | `.accessibilityLabel("Dismiss")` and a 44 pt frame |
| B8 | Toasts are never announced to VoiceOver, the error toast has no VoiceOver timing, and paywall status changes are silent. | `UI/Views/Shared/SuccessToast.swift:40-57`; `ErrorToast.swift:17-24`; `UI/Views/Paywall/PaywallView.swift:126-132` | Confirmed in code | `AccessibilityNotification.Announcement(message).post()` in `show` and on status change; VoiceOver timing for errors |
| B9 | The error toast's exit isn't animated: its `.animation` sits inside the `if let`, so it leaves with the view. | `Utilities/Views/ErrorToast.swift:76` | Confirmed in code; the visible pop is not recorded | Move the animation to the overlay container, as the success toast does |
| B10 | Reduce Motion is ignored by toasts (reproduced on video), the select-mode bar, the tour overlay and progress bar, Contact Settings expand, Stats, the index scrolls, the tour scroll and the tutorial swap. | `G/toast-in-rm` against `G/toast-in`; `SuccessToast.swift:82,85`; `MainTabView.swift:67-70`; `WalkthroughOverlayView.swift:31`; `WalkthroughStepCard.swift:77`; `PersonSettingsSection.swift:31,46,59`; `StatsView.swift:29`; `NewContactsPickerView.swift:71`; `ContactsListView.swift:162`; `PersonDetailView.swift:147`; `ContentView.swift:32` | Reproduced on video (toasts); confirmed in code (the rest) | Route each through the existing `.motion(value:)` / `MotionPolicy.withMotion`, opacity only for edge moves; P36 moves them to tokens later |
| B11 | Unlabeled controls: the "+" on Manage Frequencies and Manage Groups, and the group color picker (`ColorPicker("")` with its label hidden). | `ManageCadencesView.swift:80-82`; `ManageGroupsView.swift:57-59`; `UI/Views/Settings/GroupEditorSheet.swift:39-41` | Confirmed in code | `Button("Add frequency", systemImage: "plus")`, "Add group", `ColorPicker("Group color", …)` with the label still hidden |
| B12 | History rows open the editor through `onTapGesture`; VoiceOver hears no button. | `UI/Views/PersonDetail/PersonTouchHistorySection.swift:44-46`; `TimelineEntryView.swift:60-63` | Confirmed in code | Wrap in a plain-style `Button`, or add `.isButton`; keep the context menu |
| B13 | On the Contacts tab a select tap may play two haptics: `toggleWithHaptic` fires a light impact, and Home's `.selection` feedback on the shared selection may also fire from the background tab. | `UI/State/SelectionCoordinator.swift:56-59`; `ContactsListView.swift:114`; `HomeView.swift:174` | Suspected | Check on a device; fix with P39 |

## Couldn't verify

- Bold Text: `.previewBoldText()` renders regular weight, so every Bold Text claim needs a device (P2 acceptance).
- The person detail screen previews only in walkthrough mode; its bottom edge and the Contact Settings entry were judged from code instead (T124, T128).
- Haptics, interruptibility mid-transition, and the scroll-edge effect under the Log button need a device or new recordings.
- H5 (filter matches nobody) has never rendered; P11 renders it fresh.
