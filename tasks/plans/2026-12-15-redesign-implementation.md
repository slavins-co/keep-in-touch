---
type: plan
created: 2026-12-15
updated: 2026-12-17
status: done
phase: complete (2026-12-17); open for Brad: device checks, #439, #513, follow-ups below
owner: Brad
source: Round 2 rulings on the two review pages (read 2026-12-15); design/audits/2026-12-15-proposals.md; tasks/plans/2026-12-14-design-audit.md
---

# KIT redesign: implementation

## Summary

All of Brad's Round 2 rulings are in, and every saved ruling matches the recommendation. His decisions on this plan (2026-12-15):
- "Say hello" replaces "Your turn". Changed 2026-12-16: back to "Reach out" (#487).
- Stamp spacing gets fixed, with the remove X on the stamp's top corner like a standard avatar. Brad signs off on a spacing sheet before the stamp PR merges.
- Claude merges under Brad's merge grant.
- Brad's device checks and feedback come after the merges and become follow-up issues.

**The work:** 29 PRs.
- The audit PR comes first.
- Then 37 issues combined into 28 PRs where they share a screen or a component, in five stages:
  - B: fixes and platform;
  - C: foundation;
  - D: components;
  - E: screens;
  - F: motion and the icon.

**The pipeline:**
- Each PR is one `/implement` run in a fresh child session, started from the latest `main`.
- Claude merges it once both reviews are done and CI is green, then starts the next one.
- The one pause is the stamp spacing sign-off. While it waits, the PRs that don't use stamps keep going.

**Unknown:** the usage of one `/implement` run on this repo. Stage B (4 PRs) measures it, and later runs are paced from that reading.

## Decisions

| Decision | Claude's recommendation (main pro / main con) | Brad's change |
|---|---|---|
| **Close calls** | | |
| 1. The phrase that replaces "Your turn" (Brad's note on P10) | A, "Due now" (options below). Plain and true; one vocabulary with "Due today", "past due", "Coming up". / Cooler than B or C. | **C, "Say hello"**. Changed 2026-12-16: back to 'Reach out' (PR-7 wording rolled back) |
| 2. How the work splits into PRs | 37 issues grouped by screen. Related small bugs ship together, and small proposals fold into their neighbors: P21 into P8, P26 into P25, P11 into P9, P33 into P3, P39 into P37, P13 into P23. / Bigger diffs. | **37 issues grouped by screen, PRs combined where reasonable**: 28 PRs (the PR table below) |
| **Only Brad** | | |
| 3. The 23 visual proposals with no saved ruling (P2-P6, P10, P11, P15, P17-P19, P23, P25, P29, P31-P39), and the Bold Text and mid-transition device checks | Treat them as accepted. | **Accepted unless otherwise indicated** |
| 4. Merge cadence | Brad merges each stage's PRs after its review page. | **Brad gives a merge grant; Claude merges in logical order and grouping, to keep risk and CI time down** |
| 5. Stamp spacing sign-off, a gate inside PR-8 (P4) | Brad approves a spacing sheet before any screen uses stamps. Guards against building 8 screens on spacing he has already called awful; skipping it costs redoing those screens. | **Aligned** |
| 6. Device checks | At the PR that needs each one. | **After the PRs merge; Brad's feedback becomes follow-up issues** |
| **Clear defaults** | | |
| 7. Audit PR first | `feature/design-audit` goes to `main` after `/code-review` and `/security-review`, with DESIGN.md updated for the rulings (A2). Every implementation PR reads DESIGN.md and the previews from `main`. | |
| 8. Where it runs | In the main checkout, one PR at a time, a fresh child session per PR running `/implement` (review skills at session level, never nested). The Xcode bridge renders previews from this checkout. | |
| 9. Settled close calls | P12 keeps the tab bar. P13 keeps the full-screen cover. P21 keeps the confirmation. P24 pins the purchase block at AX sizes (measured at 55% of the screen at AX 5). P27 is unchanged. B13 isn't filed; the haptics check after PR-26 covers it. | |
| 10. Launch plan | The redesign becomes its first phase. App Store screenshots (#65) and the icon (#389) wait for it. | |
| 11. Unattended runs | Same gates as the Round 2 run: at most 80% of any 5-hour window, stop at 50% weekly, and skip anything that needs a check-in and list it. | 2026-12-16 overnight: weekly 70%; 5-hour 90%, but 80% for any window ending after 10:00 |
| **Waiting** | | |
| 12. #439 (the widget's "Group" option) | Brad picks rename-to-Frequency or list-Groups, separately. P31 leaves that option alone (I46). | |

**Decision 1, as chosen (C), changed 2026-12-16 back to "Reach out" (#487).**
- **Where the words go:**
  - Home headline: "3 people to reach out to" (one person: "Reach out to Kate.")
  - The section: "Reach out", then "Coming up" and "Later".
  - The detail headline for past due and due today: "Time to reach out."
  - The notification title: "Reach out".
- **What stays plain:**
  - Rows in the section say only "11 days past due" or "Due today".
  - Widgets say "5 days past due".
  - VoiceOver keeps the section word.
- **Notification bodies don't repeat the title:**
  - "Time to catch up with %@."
  - "Time to reach out to %@." (since #492; "Reach out to %@." repeated the title)
  - With names hidden: "Time to reach out to someone."

## Detailed plan

### Rules for every PR
- **One unit:** one PR is one `/implement <issue numbers>` run in a fresh child session, branched from the latest `main`. `/implement` stops at an open PR with both reviews done. The orchestrating session merges.
- **Read first:**
  - `design/DESIGN.md`;
  - `design/motion.md` for anything that moves;
  - `design/audits/2026-12-14-invariants.md`.
- **The spec:**
  - the issue's section in `design/audits/2026-12-15-proposals.md`;
  - the "Rulings" block at the top of that file, which overrides the sections ("Reach out" for "Your turn", the stamp spacing).
- **Reference code:** the prototype on `design-lab` (commit `f75c139`, files `DesignLab/DLAfter*.swift`, `DLStamp`, `DLPerforated`, `HYStamp`). Read it with `git show design-lab:<path>` and port it without the `DL`/`HY` prefixes. `design-lab` never merges.
- **PR body:**
  - before and after renders from the area's previews, at the states and variants in the proposal's acceptance line;
  - a string table where copy changes;
  - contrast output where colors change;
  - `motion.md` rule 12 recordings for motion;
  - the invariants touched and how each was checked;
  - "Device check after merge: ..." where one applies.
- **Previews:** update the area's `#Preview` files under `StayInTouch/StayInTouch/Previews/` so the after states render. Render through the `ios-design-pass` scripts (`render.py`, which reports `ERRS` and exits 3 on a device fallback).
- **Done:** full suite green and 0 warnings under Swift 6 strict concurrency, read from the exit code and the failure count.

### The pipeline (each run)
1. **Grant first.** Brad runs `~/.claude/hooks/merge-grant slavins-co/keep-in-touch <hours>`. A run that finds no live grant stops at open PRs and lists them.
2. **Build the PR.** Take the next PR in the order below whose dependencies are merged. Start a child session from the latest `main` and run `/implement <issues>`.
3. **Check before merging.** Read the PR:
   - CI `Build & Unit Test` green on its head;
   - both reviews run and their significant findings fixed;
   - the body complete.
4. **Merge.** Run `gh pr merge <n> --squash --delete-branch --match-head-commit <sha>`, then wait for `main`'s CI.
   - A red `main` stops the run until a fix PR lands. It guards against building the next PR on a broken base; skipping it carries the break into every later PR.
   - Branch protection isn't strict, and each PR starts from the latest `main`, so no PR needs a second CI run.
5. **Stamp gate.** PR-8 doesn't merge until Brad signs off on its spacing sheet (Decision 5). Until then the run continues with PRs that don't use stamps: PR-9, PR-10, PR-17, PR-20, PR-21, PR-22, PR-24. PR-8 is rebased on `main`, and the suite rerun, before it merges.
6. **After each stage:**
   - Publish one private review page with each merged PR's before and after, plus what to device-check.
   - Brad's feedback becomes follow-up issues (label `redesign`), filed and slotted into the queue.

### Stage A: before code (attended)
- [x] A1. Brad's answers to Decisions 1-6 recorded in this table (2026-12-15).
- [x] A2. Update DESIGN.md (done 2026-12-15; values the prototypes lacked are listed in the audit PR body):
  - fold in the Round 2 run report's spec gaps (`tasks/plans/2026-12-14-design-audit.md`, "Run report"), with values from `design-lab`'s `DLAfter*.swift`;
  - apply Decision 1's wording to the Voice table, the Home, detail and widget rows, `pastDue`'s usage line and the notification wording;
  - add a stamp spacing section: stamp-to-text gap, gaps between adjacent stamps, field inset and initial size, and a removable stamp's X as a top-trailing corner badge on the stamp, neutral, with a 44 pt hit area;
  - mark the six open questions as answered.

  Also add a "Rulings" block at the top of the proposals file.
- [x] A3. Audit plan: Brad's column filled for the Round 2 proposals, status updated, the After Round 2 boxes pointed here.
- [x] A4. Audit PR from `feature/design-audit` to `main` (merged as #476, 75b36d8), carrying:
  - the docs;
  - the DEBUG previews and `PreviewFixtures`;
  - the inventory and sheets;
  - the CLAUDE.md Design section;
  - this plan.

  Run the full suite, then `/code-review` and `/security-review` in the main session. Claude merges under Brad's grant.
- [x] A5. File the 36 new issues in stage order (done 2026-12-15: #440-#475, label `redesign`; #438 labeled too). Each body holds:
  - the goal;
  - a link to the proposal section;
  - acceptance;
  - the invariants;
  - "Depends on #";
  - the size;
  - the PR group.

  Label each `redesign` plus its area; bugs also get `bug`. Then add the numbers to the tables below.
- [x] A6. Launch plan (`tasks/plans/2026-12-14-App-Store-Launch-Plan.md`): the redesign is phase 2.5, ahead of the release path (phases 1 and 2 had all merged), and #65 and #389 wait for it. Done 2026-12-15.

### Stage B: fixes and platform
| # | Issue | Covers | Size | PR | Notes |
|---|---|---|---|---|---|
| B-1 #440 | UI-test runs use one store | B1 | S | PR-1 ✅ merged #477 `e27a34c` | Both view models built from `\.dependencies`. Makes the launch test trustworthy before C-4 changes it. **Deviation (PR-1):** `CoreDataStack.shared` itself is the seeded in-memory store under `-uiTesting`, so every `AppDependencies.shared` default and `CoreDataStack.shared` background context lands on one store, not only these two view models; the issue's other fix direction (seed the in-memory stack) is folded in. |
| B-2 #441 | Success only after the write | B2, B6 | S | PR-1 ✅ merged #477 `e27a34c` | A failed fresh start reports an error and records no hold; the quick-action haptic moves after the save. |
| B-3 #442 | Words that misstate | B3, B4, B5 | S | PR-1 ✅ merged #477 `e27a34c` | "Everyone is paused."; "Default" only on the app's default frequency (data untouched, I9, I28); inflected plurals. The grouped-birthday "N other(s)" was already inflected (#252); PR-1 adds a test for "1 other". |
| B-4 #443 | VoiceOver and the error toast | B7, B8, B9, B11, B12 | M | PR-2 ✅ merged #479 `a745388` | Dismiss label and 44 pt target; toast and paywall announcements; the exit animation; three labels; history rows as buttons. |
| B-5 #444 | Reduce Motion in eight places | B10 | M | PR-2 ✅ merged #479 `a745388` | Through the existing `.motion(value:)` / `MotionPolicy`; opacity only for edge moves. |
| B-6 #438 | #438: the Overdue intent honors custom due dates | I44 | S | PR-3 ✅ merged #480 `d58a3a1` | Start from local branch `bug/i44-overdue-intent` (`dc32980`), whose failing test is the spec. |
| B-7 #445 | iOS 26 target, API cleanup, app shell | P6 | M | PR-4 ✅ merged #481 `ecdccaa` | One test per intent on `supportedModes`; a 0-warning build. |

### Stage C: foundation
| # | Issue | Covers | Size | PR | Depends on |
|---|---|---|---|---|---|
| C-1 #446 | Color tokens and contrast | P1 | M | PR-5 ✅ merged #482 `c46f848` | none (Q5: due today in brick) |
| C-2 #447 | Type roles | P2 | M | PR-5 ✅ merged #482 `c46f848` | none; device check after merge: Bold Text |
| C-3 #448 | Motion tokens | P36 | M | PR-6 ✅ merged #483 `379f3af` | B-5; device check after merge: a tap mid-transition |
| C-4 #449 | Voice pass: app strings and notifications | P3, P33 | M | PR-7 ✅ merged #484 `44bdca2` | B-3 (plurals); Decision 1 wording; the launch UI test changes here |

### Stage D: components
| # | Issue | Covers | Size | PR | Depends on |
|---|---|---|---|---|---|
| D-1 #450 | Stamp component and spacing | P4 | L | PR-8 ✅ merged #489 `a1c7018` | C-1; the Decision 5 gate. Muted fields (Q3); 24 pt stamps on chips (Q6). The spacing sheet shows the bulk chips at 24 and 36 pt: the corner badge is about two thirds of a 24 pt stamp, so Brad picks. |
| D-2 #451 | SF Symbols pass | P34 | M | PR-9 ✅ merged #485 `8a02204` | C-1 |
| D-3 #452 | One toast | P7 | M | PR-10 ✅ merged #486 `3b2542b` | C-1, C-3 |
| D-5 #453 | Dialogs, Remove keeps its confirmation | P8, P21 | S | PR-10 ✅ merged #486 `3b2542b` | D-3 (same PR) |
| D-4 #454 | Postmark component | P5 | M | PR-11 ✅ merged #494 `4384afa` | D-1; newest `TouchEvent` (Q1) |

### Stage E: screens
| # | Issue | Covers | Size | PR | Depends on |
|---|---|---|---|---|---|
| E-1 #455 | Home register rows | P10 | L | PR-12 ✅ merged #500 `e4a1494` | D-1; groups only while searching or filtering (Q2); days in `secondaryText` (Q7) |
| E-2 #456 | Home top and empty states | P9, P11 | M | PR-12 ✅ merged #500 `e4a1494` | E-1 (same PR) |
| E-3 #457 | Select mode and the bulk bar | P12 | M | PR-13 ✅ merged #507 `2cc8358` | PR-12; stamp chips per the spacing section, corner X |
| E-4 #458 | Contacts tab and pickers | P30 | L | PR-14 ✅ merged #505 `1faf895` | PR-12 |
| E-5 #459 | Log sheet and method picker | P14 | M | PR-15 ✅ merged #498 `03e241a` | D-1 |
| E-6 #460 | Bulk log sheet | P15 | M | PR-15 ✅ merged #498 `03e241a` | E-5 (same PR); corner X |
| E-7 #461 | Detail title block and status | P17 | L | PR-16 ✅ merged #502 `810e964` | D-4 |
| E-8 #462 | Detail actions, "For next time" and the ledger | P18, P19 | M | PR-16 ✅ merged #502 `810e964` | E-7 (same PR) |
| E-9 #463 | Contact Settings sheet | P20 | L | PR-17 ✅ merged #490 `99fbb24` | PR-10 |
| E-10 #464 | Onboarding step layout | P22 | L | PR-18 ✅ merged #495 `e6fb99f` | D-1; disclosure footnote (Q4) |
| E-11 #465 | Onboarding choice steps and fresh start | P23, P13 | M | PR-19 ✅ merged #504 `db9015e` | PR-18; device check after merge: the picker pill |
| E-12 #466 | Paywall | P24 | M | PR-20 ✅ merged #491 `8fb7762` | B-4, B-7, C-1, C-2 (pinned block) |
| E-13 #467 | Settings restyle, Reset gets its own section | P25, P26 | M | PR-21 ✅ merged #496 `6fc3c58` | D-2, PR-10 |
| E-14 #468 | Manage lists | P28 | M | PR-21 ✅ merged #496 `6fc3c58` | PR-10, B-3 |
| E-15 #469 | Stats and insights | P29 | M | PR-22 ✅ merged #499 `5417239` | C-4 |
| E-16 #470 | Widgets | P31 | L | PR-23 ✅ merged #501 `3e1c53a` | D-1; New York names (Q6b); I46 untouched |
| E-17 #471 | Walkthrough card | P32 | M | PR-24 ✅ merged #506 `067f8c0` | C-4 |
| E-18 #472 | Protect unsaved changes | P16 | M | PR-25 ✅ merged #503 `2281341` | PR-10, PR-15, PR-17, PR-21 (it touches their editors) |

### Stage F: motion and the icon
| # | Issue | Covers | Size | PR | Depends on |
|---|---|---|---|---|---|
| F-1 #473 | The postmark lands, and haptics | P37, P39 | M | PR-26 ✅ merged #509 `1814685` | PR-16, PR-11, C-3; device checks after merge: haptics, a tap during the landing |
| F-2 #474 | Home log continuity | P38 | M | PR-27 ✅ merged #508 `d414600` | PR-12, PR-13, C-3 |
| F-3 #475 | App icon | P35 | M | PR-28 ✅ merged #510 `ae362f2` | none (kept last per the audit plan); device check after merge: beside Mail, dark edge |

### Stage G: close
**Added during the run:**
- #511, the Welcome title "Catch up more often." (Brad, 2026-12-17): ✅ merged #512 `dd05c62`, just before PR-28. Brad approved the icon before PR-28 merged.
- Stage G drift fix: ✅ merged #514 `8e57593` (paywall glyph column, "Data & privacy", the Notifications footer period). Stage G close-out: #515, this docs PR; its merge SHA is on the PR.
- Decision (Brad, 2026-12-17): "Contact unavailable" keeps the normal text colour, as shipped; DESIGN.md now says so.

**Open for Brad:**
- The device checks listed below, gathered from each group's review page.
- #439: which direction the widget "Group" option takes.
- #513: three AX 5 layout problems found in the Stage G review.
- The Pro marker differs: a lock and "Pro" in Contact settings, "Pro" alone in Settings.

**Follow-ups (not filed):**
- Editing the default frequency clears the other seeded `isDefault` flags (pre-existing).
- Stats shows "No data yet" for one frame before its data loads.
- The tour spotlight on Home covers only the section label.
- `WidgetDataProvider.emptyStateMessage` has no caller outside tests.
- The onboarding picker's letter headers assume a 16 pt inset.
- WhatsApp's "falling back to iMessage" note now shows as an error toast.
- Home's headline reads "Reach out to ." when the one past-due person has an empty name; PR-12 did not fix it (`HomeViewModel.shortName(for:)` returns an empty string).
- The stamp slides on a person's first log (noted in motion.md).

- [x] One review page with every screen's after render in light, dark and AX 5. Fix any drift between screens. (2026-12-17: private artifact https://claude.ai/artifact/P4VkRrxSctdJugL94vdDL5, 19 screens x 3 captured from the running app on the simulator, because Xcode's RenderPreview bridge stopped answering. Drift fixed in #514: paywall glyph column, "Data & privacy", the Notifications footer period. AX 5 layout problems filed as #513. For Brad: the Pro marker differs between Contact settings (lock and "Pro") and Settings ("Pro"). Not on the page: widgets, toasts, motion, the walkthrough, a priced paywall; these are on the device-check list.)
- [x] Device-check follow-ups filed and closed, or listed for Brad. (Listed 2026-12-17; none filed yet, because each needs Brad's phone. Feedback from them becomes issues.)
  - Bold Text across the app (PR-5; `RenderPreview` can't show it).
  - A tap mid-transition: toast, select bar, onboarding push (PR-6).
  - Onboarding first run at default and AX 5; the picker's "4 of 12 free" pill and the last row clear of the toolbar (PR-18, PR-19).
  - Widgets in tinted and clear; Lock Screen rectangular and inline; the small Overdue widget tapped with one person (PR-23).
  - The unsaved-changes dialog on a changed editor (PR-25).
  - Haptics: the landing impact, the error toast, one selection tick in Contacts select mode; a tap during the landing (PR-26).
  - The icon beside Mail on a home screen, and the dark icon's edge on a near-black Home Screen (PR-28; if it reads like Mail, #389 has the fallback).
- [x] DESIGN.md and motion.md: no "today" note left that describes the old app (each PR updates the notes for what it ships). (2026-12-17: 36 notes in DESIGN.md and 3 in motion.md, each checked against the code; both now describe `ae362f2`. One drift fixed in the doc: "Allow access" is sentence case in the app. Open question for Brad: the "Contact unavailable" label is `primaryText` in code, while DESIGN.md can be read as `secondaryText`.)
- [x] Launch plan: phase 1 done; #65 and #389 unblocked. (Phase 2.5 ticked 2026-12-17. The icon shipped in #510; #389 stays open for Brad's device check, then closes. #65 screenshots can start.)
- [x] This plan and the audit plan set to done. (2026-12-17. Still open: #513, #439's direction, the device checks above, and the Pro-marker question.)

### Counts
- **Issues:** B 7, C 4, D 5, E 18, F 3 = 37, of which 36 are new (#438 exists).
- **PRs:** 28, plus the audit PR.
