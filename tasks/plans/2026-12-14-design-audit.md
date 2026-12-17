---
type: plan
created: 2026-12-14
updated: 2026-12-17
status: done
phase: implemented; every proposal shipped through tasks/plans/2026-12-15-redesign-implementation.md (closed 2026-12-17)
owner: Brad
runbook: ~/.claude/skills/ios-design-pass (audit mode, extended from polish to redesign)
prompt: vault _System/Prompts/2026-12-14-KIT-Bespoke-Design-Audit-Session-Prompt.md
---

# KIT bespoke design audit

## Summary

Keep In Touch works and is well built, but it reads as stock SwiftUI parts combined with care. This audit takes it to an app with a point of view (type, iconography, layout, onboarding, motion, app icon) without changing what it does. It ships before 1.0: the remaining launch work in `tasks/plans/2026-12-14-App-Store-Launch-Plan.md` waits for it (Brad, 2026-12-14, settled).

- **Round 1 (direction): done 2026-12-14.** Brad picked a hybrid, the Letter book layout with Postmark stamps; iOS 26 as the minimum; and confirmed the 60 invariants. His rulings are in the Decisions table.
- **Round 2 (proposals): next, as one unattended overnight run** in a fresh weekly usage window after Brad's manual reset. The run ends at two private review pages and stops. The section "Overnight run: Round 2" below is the whole scope.
- **After Brad's Round 2 decisions:** issues filed in order, the launch plan updated, the audit PR at the merge gate.

Nothing outside `DesignLab` prototypes changes screens until Brad decides Round 2.

**Tokens:** about 4M for the whole audit. Round 1 used about 1.0M of its 1.2M. Round 2 is estimated at about 2.8M, gated by usage readings, not tokens: at most 80% of any 5-hour window, and a stop at 50% weekly. Expect 2-3 five-hour windows with 1-2 waits, so the pages may land after 09:00 (P7).

## Decisions

| Decision | Claude's recommendation (main pro / main con) | Brad's change |
|---|---|---|
| **Round 1** | | |
| R1.1 Deployment target (17, 18, 26 or 27) | **iOS 26.** Pro: the only target Apple's figures support (79% of all iPhones, 86% of the last four years, measured June 7, 2026), and no `#available` gating for glass APIs (deletes 7 fallbacks, about 25 lines). Con: excludes up to 21% of iPhones below 26 in June. | iOS 26 (2026-12-15). Implemented as a foundation issue after Round 2, not during the audit. |
| R1.2 Core-function invariants | The numbered list in `design/audits/2026-12-14-invariants.md`. | Confirmed (2026-12-15). New rule: any proposal that changes a behavior or a UI flow goes to Brad in a new artifact for confirmation, sorted into strong recommendations (Claude believes they improve the experience with minimal drawback) and genuinely close calls. |
| R1.3 Identity direction | **A, Letter book.** | **Hybrid: Letter book layout with Postmark stamp visuals** (2026-12-15). He likes the postmark visuals; the Letter book layout is cleaner; stamps replace the plain round avatars. Keep the Letter book icon, fixed so the tick starts at the envelope's top-left corner and continues exactly through its top-right corner. The Letter book onboarding description runs three lines: too long. Spec details in H1-H6 below. |
| R1.4 Round 2 timing | After the Dec 20 weekly reset. | **Overnight, unattended, in a fresh weekly window** right after Brad's manual reset (2026-12-15). At most 80% of any 5-hour window; it may pause and continue past a window. Prep may use the rest of the current week. |
| **Hybrid spec (Brad, 2026-12-15, all recommendations taken)** | | |
| H1 Layout, type, color | Letter book: a register, not cards; New York (Apple's serif) for names, headlines and dates; SF Pro for everything else; blue-black ink `#1F3B63` / `#93B4E3` is the one accent; brick `#A8321F` / `#FF8C73` only on past-due lines; paper `#FAFAFB` / `#0E1014`. | Taken |
| H2 People as stamps | Every person appears as a perforated stamp with initials (or photo), in place of round avatars: Home rows, person detail, onboarding, widgets. Stamp lettering in SF Pro Condensed or Compressed. | Taken |
| H3 Postmarks | One postmark: on person detail the stamp is cancelled by the latest touch's postmark (method and date in the ring, cancellation lines running off). Home rows keep the Letter book days column, no row postmarks. History keeps the ledger's date column. | Taken |
| H4 Signature moment | Logging a touch lands the postmark on the person's stamp: short spring (bounce 0, about 0.3 s) and an impact haptic. Reduce Motion: cross-fade. | Taken |
| H5 App icon | Envelope with its flap read as a tick, cream on ink; the tick starts at the envelope's top-left corner and passes exactly through its top-right corner. Built as an Icon Composer `.icon`; Brad judges it on device. | Taken |
| H6 Onboarding copy | Each onboarding description at most two lines at the default text size on a 6.3-inch iPhone. | Taken |
| **Round 2 run settings (Brad, 2026-12-15)** | | |
| S1 `adversarial-ios-design` | Fetch `pproenca/dot-skills` `skills/.experimental/adversarial-ios-design` (63 text files, MIT) at commit `78ad92f364fe072b432903f04e2c594bf46dcdca` into the scratchpad, never installed. The pilot's recorded `1a0106e` no longer resolves. | Yes. Fetched 2026-12-15 to `/private/tmp/claude-501/s/907370551534/scratchpad/vendor/adversarial-ios-design-78ad92f/` |
| S2 Weekly stop | Stop the run at 50% weekly usage (5-hour pause at 80% applies too). | Taken |
| S3 Bugs I44 and I46 | Reproduce each with a failing test and file a GitHub issue with the diagnosis, after Round 2's pages. Fixes later through `/implement` in their own session. | Taken |
| D1 [CHECK] invariants | Freeze I33, I44, I46 for the redesign; I33 stays as is. | OK |
| D2 CLAUDE.md schema note | Correct v10 to v11 in the audit PR. | OK |
| **Process** | | |
| P1 Branches | `feature/design-audit` becomes the audit PR; `design-lab` holds DesignLab code and never merges. | OK |
| P2 Xcode bridge | Rechecked after Brad's Claude restart (2026-12-15): the native `xcode` MCP is connected but its in-session client still waits for approval in Xcode's MCP menu (optional). The scripted client (`kit-design-audit`, `scripts/xbridge.py`) reconnected with no prompt: Xcode remembers the approval per client. Bulk renders use the script, which keeps tool output out of context. | "claude restarted. recheck." Rechecked |
| P3 Fixtures | Apple's simulator sample contacts plus "Mom" and one long fixture name. | OK |
| P4 Type in prototypes | System faces only (SF Pro widths, New York). | OK |
| P5 Lanes | Agent-file subagents (`.claude/agents/kit-*.md`), not child sessions: about 20K starting context against about 105K, and automated turns can't start sessions anyway. Each lane has a model, a tool list and a token ceiling in its file. | Claude's default (2026-12-15) |
| P6 Plan review | A HOLD pass by the `plan-reviewer` agent on this plan as step 0 of the run, applying only fixes that keep scope; the rest listed for Brad. | Run in prep instead (2026-12-15). Verdict: approve with changes. Its 15 fixes that keep scope are applied throughout this section; its two items for Brad became P7 and P8. |
| P7 Run length | The run needs about 125-215 points of the 5-hour window, so 2-3 windows with 1-2 waits; the pages may land after 09:00 and share a window with Brad's daytime use (the 80% gate leaves him 20%). Accept it. | Approved (2026-12-15): OK to run past 09:00; Brad pauses or steers it if needed. |
| P8 Updating `design-lab` | `git merge feature/design-audit` into `design-lab` instead of a rebase: same result for a branch that never merges, and no history rewrite. | Approved (2026-12-15) |
| **Round 2 proposals (2026-12-15; `design/audits/2026-12-15-proposals.md`, pages below; bugs B1-B13 and DESIGN.md's open questions are on the visual page)** | | Ruled 2026-12-15 (read from both pages' `rulings`): every saved ruling matches the recommendation. B1-B12 file, B13 doesn't; Q1-Q7 as recommended. P2-P6, P10, P11, P15, P17-P19, P23, P25, P29 and P31-P39 have no saved ruling and are accepted (Brad, 2026-12-15: "accepted unless otherwise indicated"). "Say hello" replaces "Your turn" (Decision 1 in `tasks/plans/2026-12-15-redesign-implementation.md`). |
| P1 Color tokens and contrast | Accept (visual only) | |
| P2 Type roles | Accept (visual only) | |
| P3 Voice and copy pass (in-app strings) | Accept (visual only) | |
| P4 The stamp component | Accept (visual only) | Stamps go beyond H2's surfaces (Q6), with a note: "The spacing on the stamps looks awful. If we use stamps, we must fix spacing." The X that removes a stamp goes on the stamp's top corner, like a standard avatar, not beside it. Spacing is signed off in the stamp PR (implementation plan, Decision 5). |
| P5 The postmark component | Accept (visual only) | |
| P6 iOS 26 target, API cleanup and the app shell | Accept (visual only) | |
| P7 Toasts and banners | Accept (behavior or flow, strong recommendation) | |
| P8 Dialogs and confirmations | Accept (behavior or flow, strong recommendation) | |
| P9 Home top: the headline, caught up and the filter line | Accept (behavior or flow, strong recommendation) | |
| P10 Home register rows | Accept (visual only) | Days column in `secondaryText` (Q7), with a note: Brad doesn't love the "Your turn" phrasing and wants alternatives; he chose "Say hello" (implementation plan, Decision 1). |
| P11 Home empty states | Accept (visual only) | |
| P12 Select mode and the bulk bar | Close call: keep the tab bar while selecting (I6) | |
| P13 Fresh start | Close call: keep the full-screen cover | |
| P14 The log sheet and the method picker (also Edit connection) | Accept (behavior or flow, strong recommendation) | |
| P15 The bulk log sheet | Accept (visual only) | |
| P16 Protect unsaved changes in editor sheets | Accept (behavior or flow, strong recommendation) | |
| P17 Detail title block and status | Accept (visual only) | |
| P18 Detail actions: quick actions and the Log button | Accept (visual only) | |
| P19 "For next time" and the ledger | Accept (visual only) | |
| P20 Contact Settings sheet | Accept (behavior or flow, strong recommendation) | |
| P21 Remove person: keep the confirmation | Close call: keep the Remove confirmation (I17) | |
| P22 Onboarding step layout and copy | Accept (behavior or flow, strong recommendation) | |
| P23 Onboarding picker and choice steps | Accept (visual only) | |
| P24 Paywall | Close call: pin the purchase block at AX sizes (it takes about 55% of the screen at AX 5) | Pin (2026-12-15) |
| P25 Settings restyle: root, Notifications, Data & Privacy, Import | Accept (visual only) | |
| P26 Settings: "Reset last contact dates" gets its own section | Accept (behavior or flow, strong recommendation) | |
| P27 Keep the in-app Appearance setting | Close call: keep the in-app Appearance setting | |
| P28 Manage lists: Frequencies, Groups, Paused, Snoozed | Accept (behavior or flow, strong recommendation) | |
| P29 Stats and insights | Accept (visual only) | |
| P30 Contacts tab and the contact pickers | Accept (behavior or flow, strong recommendation) | |
| P31 Home Screen and Lock Screen widgets | Accept (visual only) | |
| P32 The walkthrough card | Accept (visual only) | |
| P33 Notification templates | Accept (visual only) | |
| P34 SF Symbols pass | Accept (visual only) | |
| P35 The app icon (H5) | Accept (visual only) | |
| P36 Motion tokens and Reduce Motion | Accept (visual only) | |
| P37 The signature moment: the postmark lands (H4) | Accept (visual only) | |
| P38 Home log continuity | Accept (visual only) | |
| P39 Haptics | Accept (visual only) | |

## Detailed Plan

Context for a fresh session: repo `slavins-co/keep-in-touch`, main checkout `~/Developer/slavins-co/keep-in-touch` (never a worktree, because Xcode renders from it). `origin/main` at `bd4f80d` when this started (two commits past the prompt's `e2eebdb`: #432, #433); the audit branch is rebased on it. Runbook: `~/.claude/skills/ios-design-pass/SKILL.md` and its `references/` and `scripts/`. House style: `~/.claude/rules/design.md`. Precedence: Brad's words, house style, this repo's `design/DESIGN.md`, then any skill. Worked example: `~/Developer/slavins-co/package-tracker/design/`. Round 1 review page: https://claude.ai/artifact/6wuZboMzxVZnjwHQQDsVv8 (slug `30283fd9-0e0a-4bc4-97f3-e405ad1a8ba9`, rulings in db collection `rulings`).

### Phase 0 and 1: preflight and tools (done)
- [x] Preflight read, repo clean, worktrees left alone, `brag-output/` left alone, branch `feature/design-audit`, identity `slavins-co`.
- [x] Xcode bridge registered (local scope); `RenderPreview` returns PNGs; vetted `swiftui-expert-skill` and `compose-app-icon` copied with their LICENSE and NOTICE.

### Round 1: direction (done)
- [x] R1.1-R1.3, renders, review page, Brad's rulings recorded in the Decisions table (2026-12-15).
- Prototypes: `design-lab` commit `a11ba78`, `StayInTouch/StayInTouch/DesignLab/`: `DLFixtures.swift` (fixtures, baseline store), `DLBaseline.swift` (today's real views), `DLPolish.swift`, `DLLetterBook.swift`, `DLPostmark.swift` (stamp `DLStamp`, perforated shape `DLPerforated`, postmark `DLPostmarkView`, cancel lines `DLCancelLines`), `DLAlmanac.swift`, `DLIcons.swift`.
- Contact sheets: `docs/screens/2026-12-14-design-audit/round1/`. Tests on the audit branch: 977 executed, 0 failures.
- Early evidence for Round 2: a long name pushes the nickname to "(…" on Home; the dark-mode "Log Connection" label is white on `#4E9A66`, 3.4:1; the detail header is a centered stack; Home's large title says only the app name.

### Round 2 prep (done 2026-12-15, attended)
- [x] Rulings read and recorded; hybrid spec and run settings decided (H1-H6, S1-S3).
- [x] Scripted bridge client running (`/private/tmp/claude-501/s/907370551534/scratchpad/xb.sock`, workspace `workspace-0tW6969zht` at prep; it changes if Xcode reopens the project). Simulator `iPhone 18 Pro` (`2F534DE4-9E2C-42C4-B546-F1DB9F84C936`) attached for flow recording; Brad allows changing it freely.
- [x] `adversarial-ios-design` fetched at the pinned commit (S1).
- [x] Agent files written: `.claude/agents/kit-inventory.md` (Sonnet), `kit-preview-builder.md` (Sonnet), `kit-lens.md` (Opus), `kit-code-lens.md` (Sonnet), `kit-prototyper.md` (Opus).
- [x] CLAUDE.md schema note corrected (D2); runbook gotchas added; plan rewritten for the run.

## Overnight run: Round 2

**This section is the whole scope of the unattended run** (working rules: the approved plan is the scope; never wait for input; anything that needs a check-in is skipped and listed in the run report as a decision for Brad). Resume point: the first unchecked box.

### How it starts
Brad resets his weekly usage, then types the kickoff in this session (a typed turn, so nothing the run needs is blocked):
> Start the KIT Round 2 overnight run: tasks/plans/2026-12-14-design-audit.md, section "Overnight run: Round 2". Unattended; follow its gates.

### Start checks (run step 0)
- [x] `get_usage`: log the baseline in the run log. Weekly should be near 0; if it is above 45%, stop and say so.
- [x] `request_keep_awake` with `until: "session_idle"`. Brad keeps the lid open, the charger in, Xcode open on KIT, and the Claude app running.
- [x] Bridge alive: `python3 -I ~/.claude/skills/ios-design-pass/scripts/xbridge.py tool <sock> XcodeListWorkspaces '{}' 60`. If the socket is gone, restart it (`XB_ROOT=<repo> nohup python3 -I .../xbridge.py serve <sock> &`) and call `XcodeOpenWorkspace` through it; note the workspace id. If Xcode asks for approval, skip every render step and list it.
- [x] Agent files callable: the Agent tool's type list shows `kit-*`. If not (they were added mid-session), use `general-purpose` with `model` set as in the file and the prompt "Read `.claude/agents/<name>.md` and follow its body as your instructions; your assignment: …".
- [x] P6 plan review: done in prep (2026-12-15), fixes applied.
- [x] Scratchpad intact: `dd-lanes/` (seeded in prep with `cp -Rc dd-tests dd-lanes`), `vendor/adversarial-ios-design-78ad92f/`, `review-r1/index.html`. If a reboot cleared it: re-seed `dd-lanes` from a fresh `build-for-testing`, re-fetch the vendor folder (command in the runbook's `references/audit.md`), and for J rebuild the page from the Round 1 artifact (`read_artifact` on slug `30283fd9-0e0a-4bc4-97f3-e405ad1a8ba9`).

### Gates (check at every phase end and before every lane launch)
- **5-hour window:** launch a lane only if the current reading plus its estimate stays at or under 80%. Estimates to start from (log actuals): Opus prototyper 8-12 points, Sonnet builder 3-6, Opus lens 2-4, Sonnet code lens 2-3, adversarial reviewer 8-12, orchestrator 1-2 per phase. Inventory lane 3-6. Lenses running in parallel: add up their upper estimates before launching. A `kit-prototyper` lane takes at most 5 proposals, so it fits its estimate. At 80%: launch nothing, let lanes in flight finish, then wait for the reset with one background Bash command `until [ $(date +%s) -ge <resetsAt epoch + 120> ]; do sleep 60; done`. On waking, read `get_usage` again: still over 80%, wait again; otherwise resume at the next box. A lane in flight is never killed for the gate.
- **Weekly:** at 50%, finish the step in hand, commit what is green, write the run report and the morning reminder, and stop.
- **Orchestrator context:** open images only for the hybrid check (phase A), proposal triage (phase H) and the phase I group sheets; never print raw logs or JSON; lanes report in at most 10 lines; log readings, not narration.
- **Orchestrator context window (Brad, 2026-12-15):** lanes and subagents do all reading-heavy work so this context stays clean. Check `get_usage` context at every phase end. At about 570K tokens used (Brad set auto-compact to 700K on 2026-12-15; `get_usage` may still show 97%), finish the step in hand, tick the plan's boxes, update the run log and triage table, run the `session-recap` skill, then go on; compaction resumes from the first open box.
- **Say "stop at X% used"**, never "X% remaining".

### Lanes and how to check them
- This session, compacted, is the orchestrator (Opus). It writes assignments, runs bash-only steps (render matrix, contact sheets, commits, tests), verifies, triages and writes the pages.
- Lanes are agent-file subagents launched in the background. Writers in the main checkout run one at a time (they share the Xcode build), and a writer lane starts only when no `xcodebuild` run is in flight (wait for the test run's notification): a lane editing files during a test build gives a result for a mixed tree. Lanes build into `dd-lanes`, tests into `dd-tests`, phase F into `dd-flows`, phase K into `dd-bugs`. Read-only lenses may run three at a time, test run or not.
- An assignment is the agent name plus a few lines: area, inventory ids, files, output path, `XB_WORKSPACE`, `XB_SOCK`, render folder, ceiling.
- Checking: build lanes get an evidence check (render OK counts, `build-for-testing` result, `git status` shows only their files) and one spot check aimed at a doubt; never rerun their runs. Critique claims become proposals only after the orchestrator opens the cited tile.
- No child sessions, no pushes, no merges, no PRs. Private artifacts and the two approved GitHub issues (S3) are the only things published.

### Branch choreography
- Before any checkout or merge: no `xcodebuild` run in flight (wait for its notification); restore `project.pbxproj` if Xcode rewrote it (`git checkout HEAD -- StayInTouch/StayInTouch.xcodeproj/project.pbxproj`); commit lane output, never stash it (a stash would take the plan with it).
- `design-lab` is updated by merge (P8) before phase A and again before phase I: commit the plan on `feature/design-audit`, then `git checkout design-lab && git merge --no-edit feature/design-audit` (only DesignLab files differ, so no conflicts). After the merge the plan matches on both branches.
- On `design-lab`, commit only `StayInTouch/StayInTouch/DesignLab/` by path. Never commit or stash the plan there: its edits stay uncommitted, carry back across the checkout, and are committed on `feature/design-audit`.
- Renders and sheets are made in the scratchpad (`renders/r2/…`) and only contact sheets are committed, under `docs/screens/2026-12-15-design-audit/` on `feature/design-audit`.
- Every commit to `feature/design-audit` is followed by the full unit suite in the background: `perl -e 'alarm 2700; exec @ARGV' xcodebuild -project StayInTouch/StayInTouch.xcodeproj -scheme StayInTouch -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max,OS=27.2' -sdk iphonesimulator -derivedDataPath /private/tmp/claude-501/s/907370551534/scratchpad/dd-tests -skip-testing:StayInTouchUITests -test-timeouts-enabled YES -default-test-execution-time-allowance 120 test`. A red run is fixed before the next commit or the failing preview file is reverted and listed.

### Phases (in order)
**A. Hybrid prototypes** (`design-lab`, one `kit-prototyper` lane)
- [x] Merge `feature/design-audit` into `design-lab` (P8).
- [x] Assignment (it says: DESIGN.md and motion.md don't exist yet; the spec is H1-H6 in this plan's Decisions table): `DLHybrid.swift` with Home, person detail and onboarding 1 in the hybrid (H1-H4, H6), stamps from `DLStamp`, postmark from `DLPostmarkView`; fix `DLIcons.swift` envelope-tick geometry (H5). Previews: home, detail, onboarding, icon. Renders light, dark, and Home and detail at AX 5.
- [x] Orchestrator opens the sheet once: stamps readable at row size, stamp edge visible on paper in both modes, onboarding description two lines, tick geometry exact. One fix round at most; then commit on `design-lab`.
- [x] Copy the sheet to `docs/screens/2026-12-15-design-audit/hybrid/`. (A done: `design-lab` `dca332f`, `DLHybrid.swift`; tick geometry exact by construction and on the zoomed render; onboarding copy now two lines; spec gaps for B: `HY.secondary` `#5C6170`/`#A0A7B4` because system secondary text is about 3.5:1 on paper, `HY.stampEdge`, `HY.onInk`, bottom action buttons stop growing at AX2. Notes for H: detail at AX 5 the floating button has no backdrop over scrolled content; stamp initials are small at row size.)

**B. Spec** (`feature/design-audit`, orchestrator)
- [x] `design/DESIGN.md` from the runbook template for the hybrid: purpose (convey who to reach out to; act: log), mode (working, editorial), the idea, a states table (Home buckets, detail status lines, empty, caught up, contacts denied, paused, snoozed, unavailable, birthday), type table (New York and SF Pro roles, sizes by text style, tabular figures, Bold Text), color table with jobs and contrast (H1 values), layout (register, stamps, page margins, corners), iconography (SF Symbols outline, the stamp and postmark components, the icon H5), voice ("Your turn", past due, two-line onboarding copy), verify-before-done.
- [x] `design/motion.md` from the template: spring tokens (bounce 0, 0.25-0.4 s), the signature moment H4, Reduce Motion rules, rule 12.
- [x] `design/references/README.md` from the template (format and the screens worth capturing; no screenshots needed tonight).
- [x] `CLAUDE.md`: a "Design" section pointing at `design/DESIGN.md` as the entry point for every UI change, plus the rule that behavior or UI-flow changes go to Brad in their own artifact.
- [x] Commit; tests. (B drafted by an Opus general-purpose lane, about 327K tokens, reviewed in full by the orchestrator; spot checks passed: SDK symbols, `columnWidth`, `showsAllCaughtUpBanner`, iPhone-only, Quarterly 90/10, UI test strings, contrast. No Swift changed since the last green suite at `251c254`, so no new test run. DESIGN.md's six open questions go to the review pages in J.)

**C. Inventory** (`kit-inventory` lane)
- [x] Output `design/audits/2026-12-15-inventory.md`. Orchestrator checks the counts against the views folder; commit with phase D. (223 states in 8 areas; 103 cited files all exist; uncited UI files are view models and helpers. Existing previews: 3 app, 7 widget. Unplaced: What's New (no view), `SelectedAvatarChips`.)

**D. Fixtures and baseline previews** (`feature/design-audit`)
- [x] D1 `StayInTouch/StayInTouch/Previews/PreviewFixtures.swift` (DEBUG): port `DLBaselineStore` and the fixture specs from `design-lab`'s `DLFixtures.swift` under new names (`PreviewStore`, `PreviewSpec`, `PreviewPerson` and so on; no `DL*` type outside `DesignLab/`, or `design-lab` stops compiling after the phase I merge), plus a 100-person list, a contacts-denied settings row, Pro and free `PurchaseManager`s, and a Bold Text wrapper (`.environment(\.legibilityWeight, .bold)`). One `kit-preview-builder` lane with fixtures as its only file.
- [x] D2 Home and logging previews (Home states, search, filter, empty, caught up, fresh start, select mode, log sheet, bulk log, toasts). (D1: `PreviewHost`, `PreviewStore`, `PreviewFixtures`, `.previewBoldText()`; contacts-denied works for onboarding only, since Settings and Home read Contacts directly. D2: `HomePreviews.swift`, 34 previews, 34 rendered; skipped as needing a production change or interaction: H1, H3, H10, H12, H26, H28, H33, H35, H38, H40.)
- [x] D3 Person detail and its sheets (normal mode where possible; contact settings sheet, birthday, cadence, groups, edit touch, unavailable, paused, snoozed). (`PersonDetailPreviews.swift`, 34 previews, 34 rendered; spot sheet shows distinct settings states. The full detail screen renders in preview mode only, because `PersonDetailView.init` reads `AppDependencies.shared`; its sheets render in normal mode. Skipped: P10, P12, P13, P15, P16, P21, P23-P25, P36, P40, and P3 with no cadence. D4 split into D4a (onboarding, paywall) and D4b (Settings, Contacts tab) to fit the lane ceiling.)
- [x] D4 Onboarding, paywall (free and Pro), Settings and its screens, Contacts tab. (D4a: `OnboardingPreviews.swift` 19, `PaywallPreviews.swift` 12, all rendered. D4b: `SettingsPreviews.swift` 41, `ContactsPreviews.swift` 8, all rendered; Settings screens without an injection seam read `AppDependencies.shared`, so `PreviewStore.reseedShared` reseeds that store, now guarded to run only when `XCODE_RUNNING_FOR_PREVIEWS` is 1. Skipped as needing a production change: O7, O19, O23, PW6, S4, S5, S7, S10, S14, S15, S17, S21-S23, S27, S28, C2 and alerts. Fixture gap: `hundredSpecs` names all start with F, so the A-Z index shows one letter.)
- [x] D5 Widgets (each family and state), App Intents snippets, tips. The widget extension is its own folder group and target, so it can't see `PreviewFixtures`: widget fixtures go inside the widget previews file.
- [x] Each lane runs `build-for-testing`; after D5: commit, tests. (D5: `WidgetPreviews.swift` 19 with its own fixtures, `SystemPreviews.swift` 1; all rendered. App Intents have no snippet views; TipKit tips stay empty in a static snapshot; notification and Siri strings saved to `design/audits/2026-12-15-critique/notification-wording.md`. Totals: 184 previews in 8 files.)

**E. Render matrix** (orchestrator, bash only)
- [x] Every baseline preview in light and dark at the default size, light AX 3, dark AX 5, and increased contrast; the Bold Text previews; Home and detail on iPhone 17e and iPhone 18 Pro Max for width. `render.py OUTDIR FILE INDEX NAME light|dark ["AX 5"|-] ["Increased Contrast"|-] ["iPhone 17e"|-]`, with FILE relative to the project (`StayInTouch/StayInTouch/...`, never absolute). Run the whole matrix as one background script that writes OK, ERRS and failure counts to a file (hundreds of renders exceed Bash's 10-minute foreground limit). Any `ERRS` line is a failure: it includes RenderPreview silently using another device. Never read PNGs here.
- [x] Contact sheets per state with ffmpeg (`references/audit.md`), committed under `docs/screens/2026-12-15-design-audit/baseline/`; commit, tests. (821 app renders OK in about 11 minutes; widget previews don't support the Contrast variant, so 19 widget contrast renders don't exist. 104 sheets of up to 10 tiles, one per area, variant and chunk, each with an `-index.md` naming its tiles; re-encoded to 13 MB. Devices sheet: Home and detail on iPhone 17e and 18 Pro Max. Scripts: `scratchpad/matrix.py`, `sheets.py`, `sheet.sh`. No Swift in this commit, so no test run.)

**F. Flows** (orchestrator, attached simulator)
- [x] Build into `dd-flows` and launch the current app (`-uiTesting` gives an in-memory store and onboarding). Record with `xcrun simctl io <udid> recordVideo` started as a background Bash command that writes its PID to a file, and stop it with `kill -INT $(cat <pidfile>)`. Taps and swipes go through the simulator control tool (`mcp__Claude_Code_iOS_Simulator__control`, attached in prep); the mid-transition tap needs two taps back to back, so it is one script sending `DeviceInteractionSynthesize` (`t x y`) twice through xbridge after `DeviceInteractionStartSession`. If either asks for an approval, skip that part and list it. Flows: onboarding first two steps, then Sample data; open a person; log a touch from Home (swipe) and from detail. Add a mid-transition tap and a Reduce Motion pass (`xcrun simctl spawn <udid> defaults write com.apple.Accessibility ReduceMotionEnabled -bool true`, relaunch, set back to false after).
- [x] Frame strips by timestamp (`references/audit.md`). If the simulator tools block, skip the phase and list it. (Done by a Sonnet general-purpose lane, about 205K tokens: 22 strips in `renders/r2/flows/strips/` with `index.md`; onboarding 6, open-person 2, log-home 4, log-detail 4, and both log flows again with Reduce Motion on. Skipped: the mid-transition tap, since each bridge tap takes about 1 s and the second landed after the 0.5 s open finished. With Reduce Motion on, the sheet and detail transitions looked about as long as without. Reduce Motion set back to off and read back.)

**G. Critique** (read-only lanes, up to three at once; outputs in `design/audits/2026-12-15-critique/`)
- [x] G1 Stock-parts verdicts: one `kit-lens` lane, all areas. (Ran early on the light baseline sheets: `g1-stock-parts.md`, 55 rows, 10 Bug, 36 Craft, 9 Identity. Check at H before proposing: the stacked-toast bug may be a preview artifact (H34 and H36 call the shared toast managers in `onAppear`); the double Continue on onboarding tiles O16 and O17 may be the fixture.)
- [x] G2 Lenses 1-3 (spec and house style; HIG and accessibility; layout and hierarchy) for each area: Home and logging; person detail and settings; onboarding, paywall and system surfaces. Nine `kit-lens` lanes. The spec they judge against is the hybrid DESIGN.md, so they also say how far today's app is from it. (Nine outputs `g2-l<lens>-<area>.md`: Home 28/24/32, detail and Settings 41/25/32, onboarding and system 35/20/26 findings. Evidence fixes during G: shared toast managers and a Limited Access alert leaked between previews rendered in one process, covering Home tiles 29-33 and the detail Bold Text tiles; those were re-rendered in isolation and the sheets rebuilt. H5 never shows its filtered empty state. Bold Text: `.previewBoldText()` renders at regular weight in RenderPreview, so Bold Text is unverified from previews; check it on a device. Onboarding steps, PW3 and the Lock Screen widgets settle asynchronously, so static snapshots caught them mid-load and light and dark disagreed; they were re-rendered with `XB_SNAPSHOT_DELAY=2` (interactive mode, new in `render.py`).)
- [x] G3 Lens 4 (motion) once on the flow strips; skip if F was skipped. (`g3-motion.md`: 13 findings, 4 Bug. Reduce Motion doesn't reach the toasts, Undo banner or select bar; Home updates the list while the log sheet still covers it; system sheets take the same 0.5 s with Reduce Motion on, which is iOS's own behavior (keep stock). Suspected bug: the tour card appeared on Home right after in-session onboarding despite #402 and I22; triage traces it.)
- [x] G4 Lens 5 (API correctness) per area: three `kit-code-lens` lanes. (`g4-code-home.md` 18 (8 Bug), `g4-code-detail-settings.md` 11 (4 Bug), `g4-code-onboarding-widgets.md` 21 (6 Bug). Repeated across lanes: toasts and walkthrough skip the `.motion` Reduce Motion helper; the error toast's close button has no label; toasts aren't announced to VoiceOver; `openAppWhenRun` deprecated in iOS 26; dead `#available` gates at the iOS 26 move.)
- [x] G5 `adversarial-ios-design` once: read its `SKILL.md`, `gotchas.md` and `metadata.json` in the orchestrator, pin the house-style overrides (`color-system-backgrounds`, `color-label-ladder`, plus any rule that fails only because of the hybrid's paper color or serif), then one `kit-lens` lane runs its reviewer protocol with a 400K ceiling. (`g5-adversarial.md`: FAIL, 31 of 56 rules (nav 4, flow 10, layout 3, color 3, type 2, glass 1, state 3, motion 1, haptic 2, craft 2), about 328K tokens. For Brad: its undo-instead-of-confirm fix for Remove conflicts with I17.)

**H. Triage and proposals** (orchestrator)
- [x] Dedupe all findings into the triage table below. Deviation: with about 400 findings the table lives in `design/audits/2026-12-15-triage.md` (written by an Opus triage lane), not in this file; proposals in `design/audits/2026-12-15-proposals.md`. The orchestrator verifies both. Original text: (finding, class, size, evidence, source, fix direction), writing each row into this file as it is decided so a compaction mid-phase loses nothing. Open each area's contact sheet once and check every cited tile on it before a finding becomes a proposal.
- [x] Number proposals and group them: foundation (tokens, type, color, the stamp and postmark components, iOS 26 target); screens (Home, person detail, logging, onboarding, paywall, Settings); widgets and system surfaces; notification wording; iconography and the app icon; motion. Each gets: problem with evidence, proposal, why (principle, house style or HIG), size, invariant risk (I-numbers), dependencies, and an implementation spec (files and views, tokens, acceptance renders and states, motion spec, tests affected).
- [x] Mark each proposal "visual only" or "changes behavior or a UI flow" (R1.2 rule). Sort the second kind into strong recommendations and genuinely close calls.
- [x] Bugs found by the critique are listed for filing after Brad's OK (not filed tonight), except S3.
- [x] Write `design/audits/2026-12-15-proposals.md`; commit, tests. (Triage lane about 549K tokens: 426 findings, 236 rows, 189 to proposals, 15 to bugs, 14 keep stock, 18 dropped. 39 proposals: foundation 8, screens 22, widgets and system 2, notifications 1, icons 2, motion 4; 24 visual only, 15 behavior or flow (10 strong, 5 close calls: P12, P13, P21, P24, P27). Bugs B1-B13; B1 `-uiTesting` splits the app across an in-memory and the on-disk store, which explains the tour card after onboarding and the stale Home on first launch. Orchestrator checks: decisions section read in full; tiles for P9, P10, P14, P17, P20, P22, P31 opened; B1, B4, B7 confirmed in code. Widget sheets: static renders restored for home-screen families, delayed renders kept for Lock Screen. No Swift, no test run.)

**I. After renders** (`design-lab`, `kit-prototyper` lanes, one group at a time)
- [x] Merge `feature/design-audit` into `design-lab` (P8; done 03:20, `44a57fd`). Lanes: I-1 foundation P1-P5; I-2 Home P9-P13; I-3 logging and system P7, P8, P14-P16; I-4 detail P17-P21; I-5 onboarding, paywall, walkthrough P22-P24, P32; I-6 Settings P25-P29; I-7 Contacts, widgets, wording, symbols, shell P30, P31, P33, P34, P6; I-8 motion keyframes P37 (P36, P38, P39 text only). Each lane writes `renders/r2/after/<group>/` with `pairs/` and `index.md`. Done: I-1 (20 pairs, `DLAfterFoundation.swift`, `AF` tokens with muted stamp fields; spec gaps for DESIGN.md listed in its index), I-2 (20 pairs, `DLAfterHome.swift`), I-3 (17 pairs, `DLAfterLogging.swift`; dialogs drawn as stand-ins because static renders skip system presentations), I-4 (20 pairs, `DLAfterDetail.swift`); 5-hour 53% at 03:52. I-5 (18 pairs, `DLAfterOnboarding.swift`; pinned paywall at AX 5 takes about 55% of the screen, which matters for the P24 close call), I-6 (18 pairs, `DLAfterSettings.swift`, P27 text only). Render trap from I-6: a one-line `#Preview("…") { View() }` made Xcode render the wrong index while printing OK; baseline preview files have none (checked), later lanes write previews over several lines. I-7 (19 pairs, `DLAfterSystem.swift`: Contacts register, widgets drawn at widget sizes, notification banner mocks, symbol specimen; P6 mostly text only). I-8 (P37 keyframes, P35 icon pair) and the J page builder (Opus, files only; the orchestrator publishes) started 04:15. Scratch scripts: lanes overwrote `sheet.sh`, so the orchestrator's is now `kit-sheet.sh`. For each proposal group (at most 5 proposals per `kit-prototyper` lane; split bigger groups), an after preview per proposal next to its before, rendered light and dark (AX 5 where type or layout changes). Orchestrator checks each group's sheet once.
- [x] Commit on `design-lab`; copy the before-and-after sheets to `docs/screens/2026-12-15-design-audit/proposals/` on the audit branch. (`design-lab` `f75c139`: 8 `DLAfter*.swift` files. 139 pairs and strips, re-encoded to 900 px, 8.9 MB, with each group's `index.md`. I-8: P37 landing keyframes and Reduce Motion cross-fade, P35 icon pair and small sizes; gaps: the status body reflows about 22 pt during the landing, and the dark icon's edge vanishes on a near-black home screen.)

**J. Review pages** (orchestrator; template: `/private/tmp/claude-501/s/907370551534/scratchpad/review-r1/index.html`, publish from files, then declare `db`)
- [x] J1 "KIT redesign, round 2": visual proposals, each with before and after side by side, Accept / Reject / Steer and a note, saved to db `rulings`. Sorted close calls, then only-Brad items, then clear defaults with one accept-all.
- [x] J2 A separate new artifact, "KIT redesign, behavior and flow changes": only the proposals that change a behavior or a UI flow, sorted strong recommendations first (accept-all), then close calls, each naming the invariants it touches.
- [x] Add every proposal to the Decisions table with Brad's column blank; record both page URLs and slugs here. J1: https://claude.ai/artifact/FpyzX9E7AQXppRoP1mqZu4 (slug `78130554-c003-458d-8f80-695fc21a9d0b`; 24 visual proposals, 8 decisions from DESIGN.md's questions, 13 bugs to approve for filing, 3 device checks; 88 files). J2: https://claude.ai/artifact/21zDv36FQXNQkZ5PxExJGj (slug `083c6743-d247-4056-90cc-373f16ffc63c`; 10 strong recommendations, 5 close calls; 58 files). Both private, `db` declared, rulings in collection `rulings` with ids `r2-p<n>`, `r2-b<n>`, `r2-q<n>`, `r2-dev-<x>`. Built by an Opus lane (about 294K tokens) from `scratchpad/r2build/`, checked in headless Chromium at phone and desktop width, light and dark.

**K. Bugs I44 and I46** (S3; skip if the weekly gate is near)
- [x] Commit the plan first: `origin/main` doesn't track it, so it is absent from the working tree on these branches; tick K's boxes after returning.
- [x] For each, on a local branch from `origin/main` (`bug/i44-overdue-intent`, `bug/i46-widget-group-option`, never pushed): one failing unit test, run alone with `-only-testing` into `dd-bugs`, output captured; commit the test on the bug branch before leaving it.
- [x] File each issue with `gh issue create` from the repo (public: the text is public): the diagnosis (file:line), the test code and its failing output, and the fix direction. I46 has two fixes, rename the option or list Groups, and both change behavior (R1.2), so its issue states both directions without picking one. Return to `feature/design-audit`. (Done 04:40 by a Sonnet lane plus the orchestrator: `bug/i44-overdue-intent` `dc32980`, test `CoreDataPersonRepositoryTests/testFetchOverdueHonorsCustomDueDateLikeHome` fails at line 203; `bug/i46-widget-group-option` `c4f4eab`, test `WidgetDataProviderTests/testSnapshot_groupFilter_matchesRealGroupMembers` fails at line 236; both local, not pushed. Filed #438 (I44) and #439 (I46) with label `bug`, after scrubbing absolute paths and Brad's name from the bodies.)

**L. Run report and wrap** (orchestrator)
- [x] Run log complete; usage per phase; what was skipped and why, as numbered decisions for Brad.
- [x] Apple Reminders, list `Claude`: "Review KIT redesign round 2 pages" with both URLs and this plan's path, due at the first 09:00 after the run ends (never between 22:00 and 09:00), then `~/.claude/bin/reminder-alert <id>` and check the `Alarms:` line. (Created `E91D7BEA-74A4-4B21-9F5B-1A49533B0835`, due 2026-12-15 09:00; alarm read back at 14:00 UTC.)
- [x] Plan status `round 2 ready for Brad`; final message: the two pages, the decisions, what is open.

### Run log
Times are from `date` from 02:20 on; earlier run rows are approximate.

| Time | Phase | 5-hour % | Weekly % | Note |
|---|---|---|---|---|
| 2026-12-15 00:05 (prep) | prep | 53 | 97 | Round 1 rulings read; prep before Brad's reset |
| 2026-12-15 (prep) | P6 | - | - | plan-reviewer HOLD, about 110K tokens: approve with changes; 15 fixes applied, P7 and P8 approved by Brad |
| 2026-12-15 00:45 | step 0 | 64 | 99 | kickoff received; holding for Brad's weekly reset (start rule: weekly at most 45%), checking every 10 min; bridge, agents, scratchpad OK; Mac on battery at 4% |
| 2026-12-15 01:38 | step 0 | 0 | 0 | Brad reset weekly; baseline; window resets 06:30 EST; run starts |
| 2026-12-15 01:50 | A, C | 6 | 1 | prototyper about 100K tokens, inventory about 133K; per-lane cost far under the estimates |
| 2026-12-15 02:05 | B, D1-D4 | 16 | 3 | spec lane about 327K tokens; preview lanes 79-102K each; context 296K of 700K |
| 2026-12-15 02:16 | D5, tests | - | - | `186856f`: 977 tests, 0 failures, exit 0; matrix started (920 renders, about 1 per second); G1 and two G4 lanes started early on light sheets and code |
| 2026-12-15 02:45 | E, F, G | 35 | 5 | matrix done; flows lane about 205K; 13 lens lanes 76-160K each, adversarial 328K; context 393K of 700K |
| 2026-12-15 03:50 | I-1 to I-4 | 53 | 7 | |
| 2026-12-15 04:50 | H-L | 66 | 9 | triage 549K; 8 prototyper lanes 113-202K each; page builder 294K; bug lane 121K; context 534K of 700K. Run total: 01:38-04:50, one 5-hour window, no waits |

### Run report (2026-12-15, 01:38-04:50)
The run finished every phase in one 5-hour window (66% used, 9% weekly), with no waits. Commits on `feature/design-audit`: `7afafb1` to the last one below, every Swift-touching commit tested (977 tests, 0 failures at `186856f`). `design-lab` at `f75c139`. Nothing pushed; no PR.

**For Brad, in order:**
1. Review the two pages: J1 https://claude.ai/artifact/FpyzX9E7AQXppRoP1mqZu4 (visual, decisions, bugs) and J2 https://claude.ai/artifact/21zDv36FQXNQkZ5PxExJGj (behavior and flow). "Take every recommendation" is on each.
2. P24 close call: the prototype shows the pinned purchase block takes about 55% of the screen at AX 5, not the third the proposal estimated. Weigh that before accepting the recommendation.
3. Approve filing B1-B13 on J1 (B13 is suspected; recommendation: don't file, check on device). B1 (`-uiTesting` splits stores) undermines UI tests and the flow recordings.
4. Device checks nobody can do from previews: Bold Text, haptics, a mid-transition tap, the dark icon's tile edge on a near-black Home Screen, the "4 of 12 free" pill on the picker.
5. Issues #438 (I44) and #439 (I46) are filed; #439 needs your choice between renaming the option to "Frequency" and listing Groups.

**Spec gaps the prototypes filled (fold into DESIGN.md after Brad's rulings; prototype names in `DLAfter*.swift` on `design-lab`):** muted stamp fields with one hue each (`AF.fields`, initials 5.5-8.0:1); postmark date rule (`AF.postmarkDate`); ledger year heading (New York headline semibold); 28 pt detail block gap (`AD.blockGap`); section headings scale to 0.75 at AX sizes instead of breaking; toast surface (material, radius 22, hairline, bottom placement, 74 pt above the safe area on detail); destructive actions in system red vs the brick-only rule; bulk sheet title in the content (needs iOS 18 `toolbar(removing: .title)`) or a shorter button; pinned bars get a solid ground and hairline at AX sizes; 44 pt and 24 pt onboarding stamps, 36 pt stamps on Paused and Snoozed rows, 41 pt walkthrough card corner; Settings icon column 28 pt, hidden at AX sizes; pace bars track and scale; widget radius 22, padding 16, type capped at AX1, small widget shows one person at AX sizes; filter badge; select check in ink, unselected circle in `stampEdge`; status body reflow during the postmark landing needs a layout animation or reserved height; copy: two-line Contacts permission ("…They never leave this phone."), empty address book body, leap-day notification title, notification body that doesn't repeat "Your turn", rectangular Lock Screen wording, remove dialog wording.

**Unverified or skipped:** H5's filtered empty state (preview never filters), the full person detail outside walkthrough mode, the states listed as needing a production change in phase D (H1, H3, H10, H12, H26, H28, H33, H35, H38, H40; P10, P12, P13, P15, P16, P21, P23-P25, P36, P40; O7, O19, O23, PW6; S4, S5, S7, S10, S14, S15, S17, S21-S23, S27, S28; C2; X1-X9, X20), interruptibility (no mid-transition recording), Bold Text.

### Triage table (filled in phase H)
| # | Finding | Class | Size | Evidence | Source | Fix direction | Issue |
|---|---|---|---|---|---|---|---|

### After Round 2 (attended, after Brad's decisions)
These steps now run as Stage A of `tasks/plans/2026-12-15-redesign-implementation.md` (A4 audit PR, A5 issues, A6 launch plan); tick them here as they land there.
- [ ] File accepted and steered proposals as issues in order: foundation (iOS 26 target, tokens, type, color, stamp and postmark components, icon set), then components, then screens, then motion and the signature moment, then the app icon. Each implementable through `/implement`, with before and after renders in its PR body and `motion.md` rule 12 recordings for any motion change.
- [ ] Update the launch plan: the redesign becomes its first phase, ahead of the remaining launch work; App Store screenshots (#65) and the icon (#389) depend on it.
- [ ] Audit PR from `feature/design-audit`: spec docs, previews, inventory, contact sheets, prototype renders. Full suite green on every commit. `/code-review` in the main session (KIT CLAUDE.md: review skills run directly, not nested); `/security-review` likewise, attended, since inline it ends the turn. Stop at the merge gate.
- [ ] Gotchas from the run added to the `ios-design-pass` skill files.
