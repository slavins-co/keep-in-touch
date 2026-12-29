# Keep In Touch - iOS Personal CRM

## Project Overview

**App Name:** Keep In Touch (internally "StayInTouch" - module, directories, Core Data model all use the old name)
**Bundle ID:** `slavins.co.KeepInTouch`
**Platform:** iOS 26.0+ | Swift + SwiftUI | One external dependency (TelemetryDeck via SPM)
**Language mode:** Swift 6 (`SWIFT_VERSION = 6.0`, `SWIFT_STRICT_CONCURRENCY = complete` on all targets, since #344). Data-race-safe; keep it that way - new code must compile clean under strict concurrency. Core Data repos are `@unchecked Sendable` (context confined to `performAndWait`); UI/singletons are `@MainActor`; lower layers stay nonisolated. `MainActor` default-isolation was evaluated and rejected for this single mixed-layer target (issue #344; tasks/ARCHITECTURE-REVIEW.md section 3.4)
**Architecture:** Clean Architecture with Repository Pattern
**Persistence:** Core Data (V1); CloudKit sync is a deferred V2 plan (#79), not implemented

Privacy-first iOS app that tracks "last touch" dates, organizes contacts into SLA cadence groups, and provides gentle reminders when relationships need attention.

## Key Documents

- **[FINAL-PRD.md](./FINAL-PRD.md)** - Complete product requirements
- **[design/DESIGN.md](./design/DESIGN.md)** - The UI reference: tokens, components, screens and voice (with `design/motion.md`). The old `Figma Mockup/` folder predates the redesign and no longer reflects the app.

## Build & Test

```sh
# Toolchain: Xcode 27.2 / iOS 27.2 SDK (deployment target 26.0 since #445)
# Build (run from repo root; -project is required since the project lives in StayInTouch/)
xcodebuild -project StayInTouch/StayInTouch.xcodeproj -scheme StayInTouch -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' -sdk iphonesimulator build

# Test
xcodebuild -project StayInTouch/StayInTouch.xcodeproj -scheme StayInTouch -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' -sdk iphonesimulator test

# Layout checks at Duo/iPad widths (#373)
# - Previews: open StayInTouch/StayInTouch/Previews/LayoutPreviews.swift in the Xcode 27.1 canvas ("Layout, ..." previews, sizes 433/469/466x678/669x951/951x669). Sizes live in `LayoutSize`.
# - Unit check: LayoutOverflowTests (runs in the normal unit suite; uses the same widths).
# - UI smoke `testRegularWidthLaunch_showsTabsAndHome` (StayInTouchUITests): the UI target is not in the shared scheme (CI stays unit-only), so run it from Xcode's Test navigator with an iPad destination, e.g. name='iPad Pro 13-inch (M5)'.
# AX 5 layout checks (#513): AccessibilityLayoutUITests (UI target, so Xcode's Test navigator, not the shared scheme). Grant Contacts first: `xcrun simctl privacy <udid> grant contacts slavins.co.KeepInTouch`; it skips without contacts. Reference shots: design/audits/2026-12-19-513-ax5/.
# iPhone Duo destination: 'platform=iOS Simulator,name=iPhone Duo' (iOS 27.1+ runtime; present on the xcode-27 CI image, see #367)
```

Background task ID: `com.slavins.keepintouch.refresh`

### Continuous Integration

`.github/workflows/ci.yml` builds the app and runs the **unit** suite (UI tests excluded) on every PR to `main` and on push to `main`, via the committed shared `StayInTouch.xcscheme`. Two matrix entries, both pinned (never `latest-stable`): `Build & Unit Test` on `macos-26` with Xcode 26.6 and `iPhone 17 Pro` (the required check), and `Build & Unit Test (Xcode 27.1)` on the `xcode-27` preview runner with Xcode 27.1 and `iPhone 18 Pro` (non-required, `continue-on-error` until it has been green for a few PRs; #367). Simulator picked by exact name on the newest runtime and logged; SwiftPM cache. ~10-13 min/run.

**`main` branch protection requires the `Build & Unit Test` check to pass before merge.** This is the only *mechanical* merge gate — enforced by GitHub itself, not by an agent. It is distinct from the `/code-review` + `/security-review` requirements below, which are conventions the agent must remember to run. `enforce_admins` is off, so a human admin can override in an emergency; agents and the normal merge button cannot.

### Cutting a release

The displayed app version comes from **build settings, not the git tag**. To release, global-replace both in `project.pbxproj` (each appears 12x: Debug/Release/Beta × App/Widget/Tests/UITests), then tag:
- `MARKETING_VERSION` → e.g. `0.5.0` (drives `CFBundleShortVersionString`, shown in Xcode Organizer + App Store Connect)
- `CURRENT_PROJECT_VERSION` → bump to a unique higher number (drives `CFBundleVersion`; must not collide with a prior TestFlight build)
- **Which scheme to archive (#394).** The TestFlight Pro grant (`BuildEnvironment.grantsProForTesting`) is compiled in only under the `BETA_PRO` flag, which only the `Beta` configuration sets.
  - App Store submission and App Review: archive scheme `StayInTouch` (Release). App Review runs in the sandbox, so it must get a Release archive or the reviewer gets Pro and never sees the paywall or Restore.
  - TestFlight testers who should have Pro: archive scheme `KeepInTouch Beta` (Beta). Never submit a Beta archive for review.
  - Both archives share the bundle ID and every version setting, so App Store Connect can't tell them apart and rejects a second upload with the same `CURRENT_PROJECT_VERSION`. Bump `CURRENT_PROJECT_VERSION` between a Beta and a Release archive of the same `MARKETING_VERSION`, and note which build number is the Release one before picking a build for review.
- Then `git tag vX.Y.Z && git push origin vX.Y.Z`. The tag only feeds the in-app About-screen label (`GeneratedVersion.swift`) - it does **not** set the archive version.

## Git & Build Mechanics

- **Build-stamp noise before git ops** - Xcode can leave a "Recovered References" group in `project.pbxproj`, dirtying the tree before a checkout/merge/commit. Clear it first: `git checkout HEAD -- StayInTouch/StayInTouch/Utilities/GeneratedVersion.swift StayInTouch/StayInTouch.xcodeproj/project.pbxproj`. (`GeneratedVersion.swift` itself no longer churns per-commit - the build phase derives its build number from `CURRENT_PROJECT_VERSION`, not the git commit count.)
- **Read the PR base before git ops** - get it from `gh pr view --json baseRefName` before rebasing/merging/committing; don't assume `main`.
- **`tasks/` is gitignored** (`.gitignore` line 45). `tasks/todo.md` and `tasks/lessons.md` are already tracked and commit normally, but any NEW file under `tasks/` is ignored and needs `git add -f`. After a stash/pop across branch switches, take the target branch's version if these files conflict.
- **Crash + background-build diagnostics** - for an iOS crash, read `~/Library/Logs/DiagnosticReports/*.ips` for the exact file+line instead of chasing `simctl log show`. When running `xcodebuild` in the background, don't pipe through `tail` - tail's exit 0 masks xcodebuild's real status; capture xcodebuild's own exit code or read the result file.
- **xcodebuild fails right after an Xcode update** - the matching simulator runtime is likely uninstalled; install it (Xcode > Settings > Components, or `xcodebuild -downloadPlatform iOS`) before debugging further. Use the canonical `-project StayInTouch/StayInTouch.xcodeproj` command from Build & Test above.
- **Run review skills in the `review-runner` subagent** - `/code-review`, `/security-review` and `/simplify` run only inside the `review-runner` agent (Agent tool, `subagent_type: "review-runner"`, naming the skill, its args, the absolute repo path and the head under review), never inline and never in a general-purpose agent. Inline, `/security-review` ends the turn as soon as its report is done, and the session stops mid-task; `~/.claude/hooks/review-gate.py` denies every route except `review-runner`. The skills review the session's own folder, not a `cd`, so launch them from a session rooted in this repo or its worktree, checked out at the branch under review. `review-runner` stops with `FOLDER MISMATCH:`, `HEAD MISMATCH:` or `EMPTY DIFF:` otherwise: fix the cause, never review by hand instead. It never posts PR comments: to put findings on a PR, post the report it returns. In a worktree, confirm `pwd` is inside the worktree before each edit.

## Architecture

Four layers, dependency inward only:
1. **Domain** - Pure Swift entities and protocols. No SwiftUI or Core Data imports.
2. **Data** - Core Data repositories, entity-to-domain mappings (`Data/Mappings/`), Contacts framework integration
3. **UseCases** - SLA calculations, notification scheduling, contacts sync, demo data
4. **UI** - SwiftUI views + ObservableObject view models

Repository pattern: protocol in Domain, Core Data implementation in Data. UUID foreign keys (not NSManagedObject relationships) in V1.

**Core Data ↔ domain naming quirk** (predates the #241 rename; read `Data/CoreData/Mappings/` before writing predicates): Core Data entity `Group`/`GroupEntity` = domain `Cadence`; Core Data entity `Tag`/`TagEntity` = domain `Group`; `PersonEntity.groupId` = domain `Person.cadenceId`; `PersonEntity.tagIds` = domain `Person.groupIds`.

## Core Data Schema

Current model version: **v12** (`Shared/StayInTouch.xcdatamodeld`; v1-v12 retained for lightweight migration). Entity names below are the **Core Data** names - see the naming quirk above for domain equivalents. This section mirrors the live `.xcdatamodel`; when adding attributes, update both.

**Person** (domain `Person`) - `id: UUID`, `cnIdentifier: String?`, `displayName: String`, `nickname: String?`, `initials: String`, `avatarColor: String`, `groupId: UUID` (cadence FK), `tagIds: Transformable [UUID]` (domain `groupIds`), `lastTouchAt: Date?`, `lastTouchMethod: String?`, `lastTouchNotes: String?`, `nextTouchNotes: String?`, `isPaused: Bool`, `isTracked: Bool`, `notificationsMuted: Bool`, `customBreachTime: String?` (LocalTime JSON), `snoozedUntil: Date?`, `customDueDate: Date?`, `birthday: String?` (Birthday JSON), `birthdayNotificationsEnabled: Bool` (default YES), `groupAddedAt: Date?`, `contactUnavailable: Bool`, `isDemoData: Bool`, `createdAt: Date`, `modifiedAt: Date`, `sortOrder: Int64`, `preferredMessenger: String?`

**Group** (domain `Cadence`) - `id: UUID`, `name: String`, `frequencyDays: Int64` (renamed from `slaDays`, renamingIdentifier set), `warningDays: Int64`, `colorHex: String?`, `isDefault: Bool`, `sortOrder: Int64`, `createdAt: Date`, `modifiedAt: Date`

**Tag** (domain `Group`) - `id: UUID`, `name: String`, `colorHex: String`, `sortOrder: Int64`, `createdAt: Date`, `modifiedAt: Date`

**TouchEvent** - `id: UUID`, `personId: UUID`, `at: Date`, `method: String`, `notes: String?`, `timeOfDay: String?`, `createdAt: Date`, `modifiedAt: Date`

**AppSettings** (singleton row) - `id: UUID`, `theme: String`, `notificationsEnabled: Bool`, `breachTimeOfDay: String` (LocalTime JSON), `digestEnabled: Bool`, `digestDay: String`, `digestTime: String` (LocalTime JSON), `notificationGrouping: String?`, `badgeCountShowDueSoon: Bool` (default NO), `dueSoonWindowDays: Int64`, `demoModeEnabled: Bool`, `analyticsEnabled: Bool` (default NO), `analyticsAnswered: Bool` (default NO, v12), `lastContactsSyncAt: Date?`, `onboardingCompleted: Bool`, `appVersion: String`, `hideContactNamesInNotifications: Bool` (default NO), `birthdayNotificationsEnabled: Bool` (default NO), `birthdayNotificationTime: String?` (LocalTime JSON), `birthdayIgnoreSnoozePause: Bool` (default YES), `tutorialCompleted: Bool` (default NO), `tutorialVersion: String?`, `lastSeenAppVersion: String?`, `isGrandfathered: Bool` (default NO, v11), `proStatusEvaluated: Bool` (default NO, v11)

## Coding Conventions

- Types: PascalCase. Properties/methods: camelCase. Enums: singular with `String` raw values, `CaseIterable`, `Codable`
- File order: imports, type definition, properties, initializers, public methods, private methods
- `guard let` for early returns, `if let` for conditional execution, no force unwrapping without documented reason
- `@StateObject` in parent views, `@ObservedObject` in children
- Extract subviews when body > 30 lines
- Views: `PersonDetailView`. Modals: `LogTouchModal`. ViewModels: `HomeViewModel`
- `Result<Success, Failure>` for async, `throws` for sync. Custom error enum per domain
- Core Data: always use `context.perform {}` for thread safety
- Contacts: fetch on-demand via `cnIdentifier`, never store phone/email in Person entity
- Date math: always use `Calendar.current.dateComponents`, never manual interval division

## Dependencies

Apple frameworks: SwiftUI, Core Data, Contacts (CNContactStore), UserNotifications, BackgroundTasks (BGTaskScheduler), WidgetKit, AppIntents, TipKit, Charts. One third-party dependency: **TelemetryDeck SwiftSDK** (SPM, `upToNextMajor` from 2.11.0 (resolved 2.14.3), app target only) for anonymous analytics. No CocoaPods.

## Apple Framework APIs

- **Docs-first, never from memory** - before writing any SwiftUI/UIKit/WidgetKit/App Intents symbol into a spec or code, confirm the exact name, availability, and return type via Context7 (`resolve-library-id` + `query-docs`) or Apple docs. Past misses (`.foregroundColor` vs `.foregroundStyle`, the widget accent modifiers, cross-window blur) surfaced only at build/review.
- **Lifecycle gotchas (App Intents, TipKit, SwiftUI, WidgetKit): see [docs/apple-framework-gotchas.md](docs/apple-framework-gotchas.md)** - when a framework fix isn't taking after one attempt, suspect wrong-lifecycle-point before iterating.

## Testing

- **Unit tests** (1325 `func test` across StayInTouchTests as of 2026-12-23; 0 failures, 0 compiler warnings on Xcode 27.2): repository implementations (in-memory Core Data), use cases, view models, notification scheduling, entity mappings, App Intents (via `IntentTestHarness`), widget snapshot logic
- **Test store**: unit tests run inside the app, so both app schemes pass `-uiTesting` to their test action and `CoreDataStack.shared` is in memory. Still inject a store (`coreDataStack:` or repositories) into anything that writes
- **UI tests**: 3 launch-only smoke/perf tests (`-uiTesting` flag → in-memory store). Flow coverage (onboarding, log touch) does NOT exist yet - planned, see tasks/ARCHITECTURE-REVIEW.md step A5
- **Manual QA**: See FINAL-PRD.md section 7

## Design

- `design/DESIGN.md` is the entry point for every UI change: read it, and `design/motion.md` for anything that moves, before touching a view. A UI change it doesn't cover updates it in the same PR.
- A change to a behavior or a UI flow goes to Brad in its own review artifact for confirmation before it is built, sorted into strong recommendations (an improvement with minimal drawback) and genuine close calls (Brad, 2026-12-15).
- What must not change: `design/audits/2026-12-14-invariants.md`. The redesign audit and its decisions: `tasks/plans/2026-12-14-design-audit.md`.

## Accessibility

- All interactive elements need `.accessibilityLabel()`. Hints describe outcomes, not gestures.
- Dynamic Type only (system text styles, no fixed font sizes)
- Status colors meet WCAG AA (4.5:1). Never rely solely on color.
- Adaptive color tokens via `DesignSystem.swift` - no `colorScheme` conditionals in views

## Performance Targets

- Cold launch < 1s, warm < 0.3s
- 60 FPS scroll with 100+ contacts (lazy loading)
- < 50 MB baseline, < 100 MB with demo data

## Privacy

- All user data local in Core Data (App Group container, `completeUntilFirstUserAuthentication` file protection). No cloud sync, no crash reporting.
- Only network egress: **TelemetryDeck** anonymous analytics (signal names + enum/count parameters, no PII). Opt-in (#570): off until the person says yes, in onboarding or Settings (`AppSettings.analyticsEnabled` with `analyticsAnswered`); held until `AgeSignalManager` says no age signal is required or the person is 18 or over, and the age range is never stored or sent (#554); declared in `PrivacyInfo.xcprivacy` (ProductInteraction and DeviceID / Analytics / not linked / no tracking).
- Contacts/Notifications: request once, graceful degradation if denied. Phone/email never persisted - fetched on demand via `cnIdentifier`.
- Demo mode isolates fake data per-row via `isDemoData` flag (same store)

## Lessons File Maintenance

- `tasks/lessons.md` uses compact 1-2 line rule format, no narratives
- New lessons: add the prevention rule only. Archive verbose entry to `tasks/lessons-archive.md` if the narrative is worth preserving
- Consolidate when file exceeds 250 lines: deduplicate, promote frequent rules to CLAUDE.md, archive stale entries

## App Store Metadata

- **Name:** Keep In Touch | **Subtitle:** Never lose track of friends
- **Category:** Productivity | **Age Rating:** 4+
- **Keywords:** contacts, friends, relationships, CRM, reminders
