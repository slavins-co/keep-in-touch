---
type: plan
created: 2026-12-15
updated: 2026-12-15
status: draft
phase: waiting on Brad's decisions 1-6
owner: Brad
source: Round 2 rulings on the two review pages (read 2026-12-15); design/audits/2026-12-15-proposals.md; tasks/plans/2026-12-14-design-audit.md
---

# KIT redesign: implementation

## Summary

All of Brad's Round 2 rulings are in, and every one matches the recommendation. Two notes change the spec before any code:
- "Your turn" is replaced (Decision 1).
- The stamp's spacing gets fixed, with the remove X on the stamp's top corner like a standard avatar. Brad signs off on a render sheet in the stamp PR before any screen uses stamps.

**The work:** 38 PRs, each stopped at the merge gate.
- The audit PR comes first.
- Then 37 issues, each one `/implement` run and one PR to `main`, in five stages:
  - B: fixes and platform;
  - C: foundation;
  - D: components;
  - E: screens;
  - F: motion and the icon.

**Pace:** Brad merges stage by stage, in 8 merge rounds after the audit PR. A stage's issues run one after another in the main checkout, each in a fresh child session. A stage can run unattended overnight and ends at open PRs plus one review page.

**Unknown:** the usage of one `/implement` run on this repo. Stage B (7 small PRs) measures it, and later stages are paced from that reading.

## Decisions

| Decision | Claude's recommendation (main pro / main con) | Brad's change |
|---|---|---|
| **Close calls** | | |
| 1. The phrase that replaces "Your turn" (Brad's note on P10) | **A, "Due now"** (options below). Plain and true; one vocabulary with "Due today", "past due", "Coming up". / Cooler than B or C. | |
| 2. How the work splits into PRs | **37 issues grouped by screen.** Related small bugs ship together, and small proposals fold into their neighbors: P21 into P8, P26 into P25, P11 into P9, P33 into P3, P39 into P37, P13 into P23. One coherent before and after per screen, and 14 fewer review runs than one PR per item. / Bigger diffs (the largest are L). Alternatives: one PR per proposal or bug (51), or one per area (about 15, XL diffs that review poorly). | |
| **Only Brad** | | |
| 3. The 23 visual proposals with no saved ruling (P2-P6, P10, P11, P15, P17-P19, P23, P25, P29, P31-P39), and the Bold Text and mid-transition device checks | **Treat them as accepted.** [ASSUMPTION] "Take every recommendation" wasn't pressed on the visual page. Every ruling Brad did save matched the recommendation, he answered the questions inside P4, P5, P10 and P31, and he asked to implement all changes. | |
| 4. Merge cadence | **Brad merges each stage's PRs after its review page, with one `merge-grant` per stage.** Dependent issues wait for those merges, because `/implement` rebases on `main` and never merges. `main` stays the one CI-gated line, with no stacked branches. / The 8 merge rounds set the pace. | |
| 5. Stamp spacing sign-off, a gate inside D-1 (P4) | **Brad approves a spacing sheet before any screen uses stamps.** Guards against building 8 screens on spacing he has already called awful; skipping it costs redoing those screens. | |
| 6. Device checks | **At the PR that needs each one:** Bold Text (C-2); a tap mid-transition (C-3, F-1); haptics (F-1); the icon beside Mail and its dark edge (F-3); the "4 of 12 free" pill (E-11). Previews can't show any of these, so a skipped check leaves an unverified claim in a merged PR. | |
| **Clear defaults** | | |
| 7. Audit PR first | `feature/design-audit` goes to `main` after `/code-review` and `/security-review`, with DESIGN.md updated for the rulings (A2). Every implementation PR reads DESIGN.md and the previews from `main`. | |
| 8. Where it runs | In the main checkout, one issue at a time, a fresh child session per issue running `/implement` (review skills at session level, never nested). The Xcode bridge renders previews from this checkout; parallel worktrees would each need their own Xcode workspace and simulator. | |
| 9. Settled close calls | P12 keeps the tab bar. P13 keeps the full-screen cover. P21 keeps the confirmation. P24 pins the purchase block at AX sizes, accepted with the measured 55% of the screen at AX 5. P27 is unchanged. B13 isn't filed; the haptics device check in F-1 covers it. | |
| 10. Launch plan | The redesign becomes its first phase. App Store screenshots (#65) and the icon (#389) wait for it. | |
| 11. Unattended stage runs | Same gates as the Round 2 run: at most 80% of any 5-hour window, stop at 50% weekly, and skip anything that needs a check-in and list it. | |
| **Waiting** | | |
| 12. #439 (the widget's "Group" option) | Brad picks rename-to-Frequency or list-Groups, separately. P31 leaves that option alone (I46). | |

**Decision 1 options.** In every option, rows under the section say only "11 days past due" or "Due today", widgets say "5 days past due", and VoiceOver keeps the section word.

| Option | Home headline | Section | Detail headline | Notification title |
|---|---|---|---|---|
| **A, Due now** (recommended) | "3 people are due for a hello." / "Kate is due for a hello." | Due now | "Due now." | "Due today" |
| B, Catch up | "Catch up with 3 people." | Catch up | "Time to catch up." | "Time to catch up" |
| C, Say hello | "Say hello to 3 people." | Say hello | "Time to say hello." | "Say hello" |

- **B's con:** "Catch up" sits right above "Coming up", two labels that look alike.
- **C's con:** cute phrasing on a screen opened daily.
- **A:** "due for a hello" matches P33's hidden-name notification ("Someone is due for a hello.").

## Detailed plan

### Rules for every issue
- **One unit:** one issue is one `/implement <n>` run and one PR to `main`. Claude never merges.
- **Read first:**
  - `design/DESIGN.md`;
  - `design/motion.md` for anything that moves;
  - `design/audits/2026-12-15-invariants.md`.
- **The spec:** the issue's section in `design/audits/2026-12-15-proposals.md`.
- **Reference code:** the prototype on `design-lab` (commit `f75c139`, files `DesignLab/DLAfter*.swift`, `DLStamp`, `DLPerforated`, `HYStamp`). Read it with `git show design-lab:<path>` and port it without the `DL`/`HY` prefixes. `design-lab` never merges.
- **PR body:**
  - before and after renders from the area's previews, at the states and variants in the proposal's acceptance line;
  - a string table where copy changes;
  - contrast output where colors change;
  - `motion.md` rule 12 recordings for motion;
  - the invariants touched and how each was checked;
  - Brad's device check, where Decision 6 lists one.
- **Previews:** update the area's `#Preview` files under `StayInTouch/StayInTouch/Previews/` so the after states render. Render through the `ios-design-pass` scripts (`render.py`, which reports `ERRS` and exits 3 on a device fallback).
- **Done:** full suite green and 0 warnings under Swift 6 strict concurrency, read from the exit code and the failure count.

### Each stage
1. **Run the issues** in the order below, in one session that starts a fresh child session per issue (or Brad types `/implement <n>` himself). Unattended runs skip and list anything that needs a check-in.
2. **End with one private review page:** every PR's before and after, accept or steer per PR, and the merge list. This guards against merging visual changes Brad hasn't seen: he steered the stamps only after seeing renders. Skipping it means rework after the merge.
3. **Steers** become commits on the open PR. Then Brad merges the stage with `~/.claude/hooks/merge-grant slavins-co/keep-in-touch <N>`.
4. **Conflicts:** a merge can leave a later PR in the same round conflicted. The stage session then rebases that PR on `main`, reruns the suite, pushes, and hands it back for its merge.

### Stage A: before code (attended)
- [ ] A1. Brad's answers to Decisions 1-6 recorded in this table.
- [ ] A2. Update DESIGN.md:
  - fold in the Round 2 run report's spec gaps (`tasks/plans/2026-12-14-design-audit.md`, "Run report");
  - apply Decision 1's wording to the Voice table, the Home, detail and widget rows, `pastDue`'s usage line and the notification wording;
  - add a stamp spacing section: stamp-to-text gap, gaps between adjacent stamps, field inset and initial size (the prototype's initials read small in their field), and a removable stamp's X as a top-trailing corner badge on the stamp, neutral, with a 44 pt hit area;
  - mark the six open questions as answered.
- [ ] A3. Audit plan: Brad's column filled for the Round 2 proposals, status updated, the After Round 2 boxes pointed here.
- [ ] A4. Audit PR from `feature/design-audit` to `main`. It carries:
  - the docs;
  - the DEBUG previews and `PreviewFixtures`;
  - the inventory and sheets;
  - the CLAUDE.md Design section;
  - this plan.

  Run the full suite, then `/code-review` and `/security-review` in the main session. Stop at the merge gate.
- [ ] A5. File the 36 new issues in stage order. The repo is public, so this is an outward step and waits for Brad's go on this plan. Each body holds:
  - the goal;
  - a link to the proposal section;
  - acceptance;
  - the invariants;
  - "Depends on #";
  - the size.

  Label each `design`; bugs also get `bug`. Then add the issue numbers to the tables below.
- [ ] A6. Launch plan (`tasks/plans/2026-12-14-App-Store-Launch-Plan.md`): the redesign becomes phase 1, and #65 and #389 depend on it.

### Stage B: fixes and platform (no dependencies among them; merge round 1)
| # | Issue | Covers | Size | Notes |
|---|---|---|---|---|
| B-1 | UI-test runs use one store | B1 | S | Both view models built from `\.dependencies`. Makes the launch test trustworthy before C-4 changes it. |
| B-2 | Success only after the write | B2, B6 | S | A failed fresh start reports an error and records no hold; the quick-action haptic moves after the save. |
| B-3 | Words that misstate | B3, B4, B5 | S | "Everyone is paused."; "Default" only on the app's default frequency (data untouched, I9, I28); inflected plurals. |
| B-4 | VoiceOver and the error toast | B7, B8, B9, B11, B12 | M | Dismiss label and 44 pt target; toast and paywall announcements; the exit animation; three labels; history rows as buttons. |
| B-5 | Reduce Motion in eight places | B10 | M | Through the existing `.motion(value:)` / `MotionPolicy`; opacity only for edge moves. |
| B-6 | #438: the Overdue intent honors custom due dates | I44 | S | Start from local branch `bug/i44-overdue-intent` (`dc32980`), whose failing test is the spec. |
| B-7 | iOS 26 target, API cleanup, app shell | P6 | M | One test per intent on `supportedModes`; a 0-warning build. |

### Stage C: foundation (after round 1; merge round 2)
| # | Issue | Covers | Size | Depends on |
|---|---|---|---|---|
| C-1 | Color tokens and contrast | P1 | M | none (Q5: due today in brick) |
| C-2 | Type roles | P2 | M | none; device check Bold Text |
| C-3 | Motion tokens | P36 | M | B-5; device check mid-transition tap |
| C-4 | Voice pass: app strings and notifications | P3, P33 | M | B-3 (plurals), Decision 1; the launch UI test changes here |

### Stage D: components (merge rounds 3 and 4)
| # | Issue | Covers | Size | Depends on |
|---|---|---|---|---|
| D-1 | Stamp component and spacing | P4 | L | C-1; the Decision 5 gate. Muted fields (Q3); 24 pt stamps on chips (Q6). |
| D-2 | SF Symbols pass | P34 | M | C-1 |
| D-3 | One toast | P7 | M | C-1, C-3 |
| D-4 | Postmark component | P5 | M | D-1; newest `TouchEvent` (Q1) |
| D-5 | Dialogs, Remove keeps its confirmation | P8, P21 | S | D-3 |

Round 3 is D-1 to D-3; round 4 is D-4 and D-5.

### Stage E: screens (tracks run side by side, each in order; merge rounds 5-7)
| # | Issue | Covers | Size | Depends on |
|---|---|---|---|---|
| E-1 | Home register rows | P10 | L | D-1; groups only while searching or filtering (Q2); days in `secondaryText` (Q7) |
| E-2 | Home top and empty states | P9, P11 | M | E-1 |
| E-3 | Select mode and the bulk bar | P12 | M | E-2 (same files); the stamp chips follow D-1's spacing and corner X |
| E-4 | Contacts tab and pickers | P30 | L | E-1 |
| E-5 | Log sheet and method picker | P14 | M | D-1 |
| E-6 | Bulk log sheet | P15 | M | E-5; corner X per Decision 5 |
| E-7 | Detail title block and status | P17 | L | D-4 |
| E-8 | Detail actions, "For next time" and the ledger | P18, P19 | M | E-7 |
| E-9 | Contact Settings sheet | P20 | L | D-5 |
| E-10 | Onboarding step layout | P22 | L | D-1; disclosure footnote (Q4) |
| E-11 | Onboarding choice steps and fresh start | P23, P13 | M | E-10; device check on the picker pill |
| E-12 | Paywall | P24 | M | B-4, B-7, C-1, C-2 (pinned block) |
| E-13 | Settings restyle, Reset gets its own section | P25, P26 | M | D-2, D-3 |
| E-14 | Manage lists | P28 | M | D-5, B-3 |
| E-15 | Stats and insights | P29 | M | C-4 |
| E-16 | Widgets | P31 | L | D-1; New York names (Q6b); I46 untouched |
| E-17 | Walkthrough card | P32 | M | C-4 |
| E-18 | Protect unsaved changes | P16 | M | D-5, E-5, E-6 |

- **Round 5:** E-1, E-5, E-7, E-9, E-10, E-12, E-13, E-14, E-15, E-16, E-17.
- **Round 6:** E-2, E-4, E-6, E-8, E-11.
- **Round 7:** E-3 and E-18.

### Stage F: motion and the icon (merge round 8)
| # | Issue | Covers | Size | Depends on |
|---|---|---|---|---|
| F-1 | The postmark lands, and haptics | P37, P39 | M | E-7, D-4, C-3; device checks: haptics, a tap during the landing |
| F-2 | Home log continuity | P38 | M | E-1, C-3 |
| F-3 | App icon | P35 | M | none (kept last per the audit plan); device check beside Mail, dark edge |

### Stage G: close
- [ ] One review page with every screen's after render in light, dark and AX 5; fix any drift between screens.
- [ ] DESIGN.md and motion.md: no "proposed" markers left.
- [ ] Launch plan: phase 1 done; #65 and #389 unblocked.
- [ ] This plan and the audit plan set to done.

### Counts
- **Issues:** B 7, C 4, D 5, E 18, F 3 = 37, of which 36 are new (#438 exists).
- **PRs:** 38, counting the audit PR.
- **Merge rounds:** 8 after the audit PR.
