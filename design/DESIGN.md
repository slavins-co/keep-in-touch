# Keep In Touch design

The entry point for how Keep In Touch looks, reads and moves. Read it before any UI change. Motion rules: `design/motion.md`. Reference screens: `design/references/`. What must not change: `design/audits/2026-12-14-invariants.md` (the I-numbers below). The decisions behind this file are rows R1.1-R1.3, H1-H6 and P4 of `tasks/plans/2026-12-14-design-audit.md`, and the Round 2 rulings at the top of `design/audits/2026-12-15-proposals.md`. Prototype: `StayInTouch/StayInTouch/DesignLab/DLHybrid.swift` on `design-lab` (DEBUG only, never merges); renders in `docs/screens/2026-12-15-design-audit/hybrid/`. Round 2's after states: `DesignLab/DLAfter*.swift` on the same branch; renders in `docs/screens/2026-12-15-design-audit/proposals/`.

**Purpose:** convey, then act. Home answers "whose turn is it to reach out?" The main action is logging a touch. Everything else (settings, stats, paywall) is quieter.
**Mode:** working, with an editorial voice. Apple restraint: one accent, color only for past due, system controls. The editorial part is the serif, the register and the stamps.

**The idea:** a letter book, the ledger a correspondent kept of letters sent and received, where the only question is whose turn it is to write. Each person is a postage stamp on its pages, and the latest touch cancels that stamp with a dated postmark. From the Letter book direction: the register instead of cards, New York for names, headlines and dates, a days column, the ledger in history. From the Postmark direction: the perforated stamp in place of round avatars, and one postmark, on person detail.

Precedence: Brad's words, then `~/.claude/rules/design.md`, then this file, then any skill. A UI change this file doesn't cover updates it in the same PR. A change to a behavior or a UI flow goes to Brad in its own artifact first (R1.2).

This spec describes what `main` ships after the redesign (`ae362f2`, 2026-12-17). Its values come from H1-H6, the phase A prototype, and Round 2, whose 39 proposals Brad accepted on 2026-12-15, with values the Round 2 prototypes filled in (named by their `DLAfter*.swift` constants).

Worked example: `~/Developer/slavins-co/package-tracker/design/DESIGN.md` (Inbound).

## States

One headline per state, in plain words; color comes after the words. Brick (`pastDue`) appears on past-due lines only. "Past due" means the overdue bucket, which includes due today: the status function counts `daysUntilDue` <= 0 as overdue (I23).

### Home

| State | Headline | Primary info | Secondary info | Status color |
|---|---|---|---|---|
| Someone past due | "3 people to reach out to"; one person: "Reach out to Kate." (the nickname when one is set and Show nicknames is on, otherwise the first name; since #449; "reach out" since #487) | "Reach out" rows: "11 days past due" or "Due today", with no section word on the row; each row's VoiceOver label keeps "reach out" | Subline "2 more coming up soon" | Brick on each past-due row's status line, "Due today" included. Not on the headline. |
| Due soon only | "2 people coming up soon" | "Coming up" rows: "Due tomorrow", "Due in 3 days" | none | no |
| Nobody due | "Next up: Kate Bell, in 4 days" | "Later" rows: "Due in 12 days", "Snoozed" | none | no |
| Caught up | "All caught up." in the headline block (#456) | "No one needs a nudge today." as its subline | "Later" rows | no |
| Searching or filtering | no headline; with a filter on, the filter line "Showing Monthly, Friend" with Clear in ink, which resets both filters (#456) | matching rows; while searching or filtering by group, a groups line under the status, so a match by group shows why (Q2) | | no |
| No one tracked | "No people yet" (leading block, #456) | "Add the people you want to keep in touch with." | Add from Contacts | no |
| Everyone paused | "Everyone is paused." (since #442; leading block, #456) | "Paused people are on the Contacts tab." | none | no |
| Filter matches nobody | "No matches" (leading block, #456) | "No one matches these filters." | Clear filters | no |
| Search matches nobody | system search empty state | | | no |
| Contacts denied, after Add from Contacts | alert "Contacts access required" | "Enable Contacts access in Settings to import contacts." | Open Settings, Cancel | no |
| Fresh start | "Welcome back" or "Feeling behind?" (since #449) | the body asks whether to reset the clock | Start fresh, Not now. Stays a full-screen cover, so only "Not now" starts the 30-day hold (P13). If the reset fails, the cover stays up with the error toast over it and no hold is recorded (#441). | no |
| Row: birthday today | the name, then `gift` in secondary text | VoiceOver adds "birthday today" | The subline may name it: "Anna's birthday is today." | no |
| Row: snoozed | "Snoozed", in "Later" | | | no |
| Row: nothing logged | days column "–" | | | no |

- Caught up shows only when nobody is due, someone has a logged touch, no search or filter is on, and there is no Next up line, which in practice means everyone left is snoozed (`HomeViewModel.showsAllCaughtUpBanner`). It never claims the user reached out to anyone (I27).
- Sections: "Reach out" (since #487), "Coming up", "Later". The section names the bucket, so its rows say only "11 days past due" or "Due today". The prototype's "This week" is out: due soon comes from each cadence's `warningDays` (Quarterly warns 10 days ahead, and a custom cadence up to its frequency minus 1), so "this week" can be false.
- The days column counts calendar days since `lastTouchAt` only, never the cadence anchor (I27).
- Empty states (P11, #456) replace the list with a scrolling leading block at the 24 pt edge: the headline, 8 pt, the line in `secondaryText`, then the action as a full-width ink capsule 16 pt below (`controlSize(.large)`, label wraps). The toolbar and search stay.
- Paused people are not on Home (I12). On the Contacts tab their row says "Paused".

### Person detail

| State | Headline (New York) | Body (SF Pro, secondary) | Stamp | Status color |
|---|---|---|---|---|
| Past due | "Time to reach out." | "9 days past due. Last in touch 3 weeks ago, by text." | cancelled by the latest postmark | Brick on the headline |
| Due today | "Time to reach out." | "Due today. Last in touch 2 weeks ago, by phone." | cancelled | Brick on the headline |
| Due soon or on track | "Next due Jan 13." | "Last in touch 5 days ago, by email." | cancelled | no |
| Nothing logged | "Next due Jan 13."; when past due, "Time to reach out." over "186 days past due. Not logged yet." | "Not logged yet." | not cancelled: no postmark | Brick on the headline only when past due |
| No due date (no cadence, nothing to count from) | none | "Not logged yet." or the last-in-touch line | | no |
| Paused | "Tracking paused." | Resume, in ink | cancelled | no |
| Snoozed | "Snoozed until Jan 13." | the last-in-touch line | cancelled | no |
| Contact unavailable | "Contact unavailable" in `text`, after `exclamationmark.triangle` in `secondaryText` (kept as shipped, Brad 2026-12-17) | "This contact may have been deleted or merged." Link to Contact and Remove, in ink; Remove asks first (P21). Quick actions disabled (I4). | initials, no photo | no |
| Not linked (#571) | the status headline for the date, as above | under it, "Not linked to Contacts." in `secondaryText` body with no glyph, then Link to Contact in ink. For someone with no Contacts card, such as after a restore; never for sample people. Quick actions off, with no line under them. | initials, no photo | no |
| Birthday | a "Birthday Jan 13" line with `gift`, in ink, opens the editor; "Birthday today" on the day, "Birthday tomorrow" the day before (P17, #461); a Feb 29 birthday counts Feb 28 in common years (I14) | | | no |
| No touches yet | the ledger says "No connections yet" | | | no |

- "Last in touch" replaced "Last talked" in #449: a text or an email isn't talking. Method phrases: Text "by text", Call "by phone", In person "in person", Email "by email", FaceTime "on FaceTime", Other: no phrase. Siri's `loggedPhrase` strings are separate and stay (I60).
- Numbers are digits everywhere, sentences included ("9 days past due"). The prototype's spelled-out "Nine" is dropped so the body matches the days column.
- The body is one or two sentences, each ending in a period: past due leads with "9 days past due." or "Due today.", then the last-in-touch sentence. VoiceOver reads the headline, then the body, as one element.
- The subtitle reads groups, then the cadence by its own name: "Friend. Bi-Weekly." Cadence names are the user's data and can be renamed, so the prototype's "Every two weeks" isn't derived from them.

### Onboarding and widgets

| Screen | State | Headline | Primary info | Secondary info | Status color |
|---|---|---|---|---|---|
| Onboarding | Contacts denied | "Keep In Touch starts with Contacts" | Description, two lines at most (H6; the copy is under Voice) | Allow access or Open Settings; Try with sample data; Continue without contacts | no |
| Onboarding | Contacts partly shared | "No one shared yet" | "You shared only some contacts. Add the people you want to keep up with." | | no |
| Onboarding | Usage stats (#570) | "Share anonymous usage stats?" | "Which features you use and how often. Never names, contacts or notes." (Voice, onboarding copy) | "Share" and "Don't share", the same button twice | no |
| Onboarding | No one in Contacts | "No one in Contacts yet" | "You can add people later from Settings." (Voice, onboarding copy) | Continue pinned; Add people as a regular button (P23) | no |
| Overdue widget | Caught up | "All caught up. No one needs a nudge today." (shared with Home) | | | no |
| Overdue widget | Nothing logged yet | "No one is due yet" | | | no |
| Overdue widget | People to reach | none; the rows are the content | up to 3 rows: stamp, name, due words with no section word ("5 days past due", "Due today", "Due tomorrow") | birthdays fill free rows (I46) | Brick on past-due words, "Due today" included. No avatar rings. |
| Birthday widget | | "Birthday tomorrow", "Birthdays today", "Birthday in 3 days" | "No birthdays this week" | | no |
| Lock Screen widgets | | Inline "2 past due, Kate next". Rectangular: the name, then "5 days past due", then "and 2 more". No stamps (monochrome and too small). | | | none; the ring's filled fraction carries status (I57) |

On tinted and clear home screens color collapses, so meaning lives in the words ("5 days past due", "Due today"), never in color alone (I57).

## Type

System faces only (P4): New York, Apple's serif, through `Font.Design.serif`, and SF Pro at its standard, Condensed and Compressed widths. Nothing is bundled, so no license file ships. Every text role uses a text style, so Dynamic Type works with no extra code. Sizes are at the default Large setting and at AX5, from the HIG's Dynamic Type table.

| Role | Face | Large size / weight | Text style (`relativeTo`) | AX5 | Notes |
|---|---|---|---|---|---|
| Home headline | New York | 34 bold | largeTitle | 60 | One sentence with a period. Hidden while searching or filtering. |
| Person name on detail, onboarding title | New York | 34 bold | largeTitle | 60 | |
| Detail status headline | New York | 22 semibold | title2 | 56 | "Time to reach out." in brick when past due or due today. |
| Row name | New York | 20 semibold | title3 | 55 | Up to 2 lines; wraps, never truncates to "(…". |
| Days column number | New York | 22 regular, `monospacedDigit()`, `secondaryText` | title2 | 56 | "days" sits under it. Secondary, so the brick status line leads (Q7). |
| Ledger date | New York | 17 regular, `monospacedDigit()`, secondary | body | 53 | "Nov 21" in a 64 pt column. |
| Ledger year heading | New York | 17 semibold, `monospacedDigit()` | headline | 53 | "2025", only where the year changes; a header for VoiceOver. |
| P.S. mark, note for next time | New York | 17 bold in ink; 17 italic | headline; body | 53 | |
| App name on onboarding | New York | 17 semibold, ink | headline | 53 | |
| Home subline, detail body, onboarding description | SF Pro | 17 regular, secondary | body | 53 | |
| Row status line, section labels, quick action labels | SF Pro | 15 regular; labels semibold | subheadline | 49 | The nickname is the row's name, not a separate line (#521). |
| Ledger method; ledger note | SF Pro | 17 semibold; 15 regular, secondary | body; subheadline | 53; 49 | "Text, morning". |
| "days" label | SF Pro | 12 regular, secondary | caption | 43 | |
| Button labels | SF Pro | 17 semibold | headline | 53 | |
| Stamp initials | SF Pro Compressed | bold, 0.6 x stamp width, one line (Stamp spacing; 0.36 in phase A and 0.42 in Round 2 both read small) | follows the stamp, which scales with `@ScaledMetric(relativeTo: .body)` | | Decorative: the stamp is hidden from VoiceOver. |
| Postmark method; date | SF Pro Condensed bold; SF Pro Compressed heavy | 0.15 and 0.19 x ring size, uppercase; date `monospacedDigit()` | follows the stamp | | Decorative; the status body says the same in words. |
| Widget name; due words | New York; SF Pro | 17 semibold; 13 regular | headline; footnote | stops at AX1 | Q6. The name on one line (the short name when the full one won't fit); the due words carry no section word. |

- APIs, checked against the iOS 27.2 simulator SDK's SwiftUI and SwiftUICore interfaces: `Font.system(_:design:weight:)` with `.serif`; `Font.width(_:)` and `fontWidth(_:)` with `.condensed` and `.compressed`; `Font.system(size:weight:design:)` for the stamp and postmark lettering, sized from the stamp; `monospacedDigit()`; `@ScaledMetric(relativeTo:)`.
- **Tabular figures** (CoreText on the macOS 26 system faces, the same families iOS ships): SF Pro, New York and SF Pro Condensed list "Monospaced Numbers" under Number Spacing, and with it all ten digits take one width (SF Pro 60.4, New York 52.5 at 100 pt). Default digits are proportional (SF Pro "1" is 44.3, "0" is 60.6), so every column of numbers takes `monospacedDigit()`: the days column, ledger dates, the postmark date. SF Pro Compressed Heavy's tabular digits vary by 0.2 at 100 pt, which doesn't show.
- **Bold Text:** system faces follow it through `legibilityWeight` with no extra code. Check every state with `.environment(\.legibilityWeight, .bold)` in a preview; the stamp and postmark lettering, set with `Font.system(size:)`, is the part to look at.
- Hierarchy from size, weight and space. Sentence case. No tracked caps, except the postmark ring, which is lettering on an object, not a label.
- Section labels stay on one line: `lineLimit(1)` with `minimumScaleFactor(0.75)`, so a long label such as "Correspondence" shrinks at accessibility sizes instead of breaking mid-word (`ADLedger`).
- Day words beat dates: "today", "tomorrow", "in 3 days". Dates read "Jan 13", with the year only when it isn't this year.
- Worst-case names for every check: "Maximiliana Longname-Fixture" (nickname "Max") and "Hank M. Zakroff" from the fixtures (P3).

## Color

Neutrals carry the page, ink is the one accent, brick is the only status color. Values are named once in `Shared/Palette.swift` (`HexPair`: light, dark and an optional Increased Contrast step), which both the app and the widget compile; `DS.Colors` reads them, and `AccentColor` in both asset catalogs is ink (`PaletteTests` pins the assets to the values). Views never use `colorScheme` conditionals. Every `.borderedProminent` button takes `.onInkProminentLabel()`, which labels it in `onInk` only while it's enabled.

| Token | Light | Dark | Job | Contrast (light / dark) |
|---|---|---|---|---|
| `ink` (`AccentColor`) | `#1F3B63` | `#93B4E3` | Everything tappable: tint, quick action labels, the Log button fill, links, toggles. Also the postmark, the app name on onboarding and the P.S. mark. Nothing else. | 10.8 / 9.0 on paper; 11.3 / 8.0 on sheets |
| `pastDue` (brick) | `#A8321F` | `#FF8C73` | Past-due lines only, due today included (Q5): a "Reach out" row's status line, the detail headline "Time to reach out.", past-due words in widgets. Never on a count, a section label or a symbol on its own. One exception outside past due (P25, #467): Import preview's line "3 invalid entries will be skipped", with its warning glyph, the one line there that needs attention. | 6.4 / 8.4 on paper; 6.7 / 7.5 on sheets |
| `paper` | `#FAFAFB` | `#0E1014` | The page on Home, Contacts, person detail and onboarding; the widget background. Sheets, Settings and the paywall keep system backgrounds. | the ground |
| `text` | system `label` | system `label` | Names, headlines, values | 20.1 / 19.0 on paper |
| `secondaryText` | `#5C6170` | `#A0A7B4` | Status lines that aren't past due, nicknames, section labels, the days column (number and "days"), ledger dates, the subline, descriptions. Replaces `.secondary` on paper. | 5.9 / 7.9 on paper; 6.2 / 7.0 on sheets |
| `onInk` | `#FFFFFF` | `#0E1014` | Labels on an ink fill: Log a connection, Get started | 11.3 / 9.0 on ink |
| `stampPaper` | `#FBFAF7` | `#2A303B` | The stamp's body | 1.0 / 1.4 against paper. Decorative; the edge separates it. |
| `stampEdge` | `#A9AFBB` | `#566072` | The perforated edge stroke, plus a hairline shadow (black 8%, radius 1, y 0.5) | 2.1 / 3.0 against paper. Decorative: stamps are hidden from VoiceOver and the name carries the person. |
| Stamp field and initials | eight muted pairs, keyed by `Person.avatarColor` (Stamp fields, below) | eight muted pairs | Telling people apart at a glance: one hue each, muted toward paper (Q3) | initials on the field 5.5-8.0 / 5.9-6.4 |
| Hairlines | system `separator` | system `separator` | Between register rows and ledger lines | decorative |

- **Never use system `.secondary` text on paper.** It is 3.4:1 on `#FAFAFB` in light mode and fails AA (6.2:1 in dark). That is why `secondaryText` exists.
- Increased Contrast: `secondaryText` steps to `#414957` / `#C3CAD5` (8.7 / 11.5 on paper). The `adaptive` helper reads the `accessibilityContrast` trait as well as light and dark (`Palette.HexPair`).
- Ink and brick never sit on the same word; brick on ink is 1.7:1.
- The postmark's ink over stamp paper: 10.8 / 6.2.
- **Destructive actions use system red**, the one exception to brick-only color: Delete connection, Remove from Keep In Touch, Erase all data, Discard changes, Delete in menus and dialogs. Set it with `role: .destructive` so the system draws it, never as a hand-picked color. Brick stays for past-due status only. In light mode system red is 3.6:1 on white, under AA for text (5.0:1 on `#1C1C1E` in dark); it is the platform's convention, and Increased Contrast darkens it (5.4:1 on white).
- The in-app Appearance setting stays (P27); the root applies it with `preferredColorScheme`. The widgets follow it through `widgetAppTheme`, the one forced-scheme exception to the `colorScheme` rule above (P31); it resolves paper for the chosen scheme, because `containerBackground` reads its style outside the view's environment.
- Retired by this spec: the green accent (`#3D6B4F` / `#4E9A66`; white on the dark green is 3.4:1, Round 1's "Log Connection" failure), the red, orange and green status colors and their dots, the summary-card tints, the yellow notes card, the green timeline dot and the avatar status rings in widgets. No green "on track" color anywhere.
- Ratios are WCAG 2.x, computed 2026-12-15 by a script (text needs 4.5:1; the icon mark 3:1). To recompute after a token change:

```python
def L(h):
    c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
def ratio(a, b):
    x, y = sorted((L(a), L(b)), reverse=True); return (x + 0.05) / (y + 0.05)
print(round(ratio('5C6170', 'FAFAFB'), 2))  # 5.92
```

**Stamp fields (Q3, `AF.fields`).** Eight hues muted toward paper, each with a dark same-hue initial in light mode and a light one in dark mode. Keyed by the light hex that `Person.avatarColor` stores, so no data changes; an unknown value falls back to lilac. Light fields sit at 1.3-1.7:1 against stamp paper; the field is decorative, the initials carry it.

| `AvatarColors` (stored hex) | Light field / initials | Dark field / initials | Initials on field (light / dark) |
|---|---|---|---|
| `#FF6B6B` coral | `#E9C7BE` / `#602D20` | `#5B3B33` / `#EEC4BA` | 7.1 / 6.3 |
| `#F38181` rose | `#E9BEC9` / `#602030` | `#5B333D` / `#EEBAC7` | 7.3 / 6.3 |
| `#FCBAD3` pink | `#E9BEDC` / `#60204C` | `#5B334F` / `#EEBADE` | 7.1 / 6.3 |
| `#AA96DA` lilac | `#CBBEE9` / `#332060` | `#3F335B` / `#C9BAEE` | 8.0 / 6.4 |
| `#95E1D3` sky | `#BEDBE9` / `#204A60` | `#334E5B` / `#BADCEE` | 6.6 / 6.1 |
| `#4ECDC4` teal | `#BEE9E5` / `#206059` | `#335B57` / `#BAEEE8` | 5.5 / 5.9 |
| `#6BCB77` green | `#BEE9C2` / `#206025` | `#335B37` / `#BAEEBE` | 5.7 / 6.0 |
| `#FFD93D` amber | `#E9DEBE` / `#604F20` | `#5B5133` / `#EEE0BA` | 5.9 / 6.0 |

## Layout

iPhone only (`TARGETED_DEVICE_FAMILY = 1`), one column.

| Where | Rule |
|---|---|
| Page margin | 24 pt on Home, Contacts, person detail and onboarding. Every block aligns to it. |
| Home, top | Toolbar: Select leading, Filter trailing, no visible navigation title ("Home" stays for VoiceOver and the app switcher, `toolbar(removing: .title)`). Then the headline and subline as the first list row (insets 4 top, 24 bottom), 24 pt from the subline to the first section label; the subline is dropped at accessibility sizes (P9, shipped in #456). |
| Register (Home, Contacts tab) | `List` with `.listStyle(.plain)` on paper (`scrollContentBackground(.hidden)`). No cards, no row backgrounds. A row is the stamp (top-aligned to the name's first line, Stamp spacing), the name block (the shown name, then the status line; no separate nickname line, #521), then the days column on the trailing edge, on the name's first baseline (number over "days", both in `secondaryText`). While searching or filtering by group, a groups line in `secondaryText` follows the status line (Q2). Stamp to text 14 pt, name block to days column at least 8 pt, row padding 8 pt, row height at least 44 pt. Hairlines start at the name's leading edge (`alignmentGuide(.listRowSeparatorLeading)`). Section labels: SF Pro subheadline semibold in `secondaryText`, as list rows (24 pt above between sections, 4 pt below). Shipped in #455 (`RegisterRow`). Contacts (#458): the same register, A-Z letters as section labels in real `Section`s with the system index (`sectionIndexLabel`, `listSectionIndexVisibility`; hidden with one section and in select mode, also on the Add Contacts picker), and with no one tracked Home's empty block with Add from Contacts, search hidden. |
| Register at accessibility sizes | From `isAccessibilitySize` the row stacks: stamp, name block, then "9 days since last touch" as a line. Names wrap. |
| Row actions | Unchanged (I5): the leading full swipe "Log", the context menu with Log and Open, the VoiceOver action "Log connection", one combined VoiceOver label per row. |
| Select mode | The tab bar stays while selecting (P12). Selected: an ink `checkmark.circle.fill` (title3) at the 24 pt edge, 14 pt before the stamp and centered on it. Unselected: an outline `circle` in `secondaryText`, since a control's state needs 3:1 (WCAG 1.4.11) and `stampEdge` is 2.1:1 on paper; the ink check and the `.isSelected` trait carry the state. No row fill. A tap toggles the row; VoiceOver hears the trait and the hint "Adds to the selection" or "Removes from the selection". The leading swipe, context menu and "Log connection" action are off while selecting (I5). Done (semibold) in the toolbar is the only exit (#457). |
| Select-mode bar (P12, #457) | One full-width ink capsule, "Log a connection (3)" (`controlSize(.large)`, headline, `monospacedDigit()`, the label wraps and the capsule grows), in `safeAreaBar(edge: .bottom)` on each tab's content, so it sits above the tab bar with the system scroll edge effect and no band of its own; 24 pt sides, 8 pt above and below. With nothing selected it says "Select people to log" in `secondaryText` body, centered in the capsule's 50 pt. While "Forgot someone?" edits the last batch (I7), "Editing last batch" (subheadline, `secondaryText`, with `person.crop.circle.badge.plus`, wraps) leads the bar and the capsule says "Save changes (2)". VoiceOver: "Log a connection with 3 people". It arrives with `Motion.quick` from the bottom, opacity only with Reduce Motion. |
| Recent (select mode) | "Recent" in the section-label style (a header for VoiceOver) on paper, 8 pt above the chips, 24 pt below them to the first section label. Chips (Stamp spacing) 8 pt apart, scrolling sideways from the 24 pt edge, names on one line: "Kate, Maximiliana, Mom", "+2" past three stamps. At accessibility sizes the chips stack at the edge and the names wrap. VoiceOver: "Select Kate Bell, Mom", hint "Replaces the selection with these people". |
| Person detail | Title block leading: the shown name (a header for VoiceOver), then "Friend. Bi-Weekly.", then, only when a nickname is shown, the full name as a quiet meta line in `secondaryText`, then the birthday line. The cancelled stamp trailing, top-aligned, 12 pt from the title; at accessibility sizes it sits above the title, 16 pt over it. Then the status (headline and body; Resume as an ink text button when paused), the "Contact unavailable" block when it applies (label with the outline glyph, one line, then Link to Contact and Remove as ink text buttons 28 pt apart, stacked at accessibility sizes), the quick actions as ink labels in a row 28 pt apart (stacked full width at accessibility sizes), "For next time" between hairlines, then the ledger. Blocks 28 pt apart (`DS.Spacing.block`), 8 pt from the bar to the name, 24 pt below the last block. The inline navigation title appears only once the name has scrolled away (`onScrollVisibilityChange` at 0.2, a `principal` toolbar item fading with `Motion.fade`); `navigationTitle` stays for VoiceOver and the app switcher (#461). |
| Quick actions (P18, #462) | Outline glyph and word, subheadline semibold, in ink; sized to content with a 44 pt target (frame plus `contentShape`). An action that can't run turns `secondaryText`, and one `secondaryText` subheadline line under the row says why: "No phone number or email in Contacts.", "No phone number in Contacts." (Message and Call off) or "No email in Contacts." (Email off). While the contact is unavailable (I4) or not linked (#571) all three are off with no line, since the block above says so. A set messenger preference shows as a 6 pt ink dot on the Message glyph. Long-press menus unchanged. |
| Ledger (history) | Heading "Correspondence", with "See all" and "Hide" trailing in ink past 3 touches. One line per touch: the date in a 64 pt column, then the method (and time of day) and the note. At accessibility sizes the date sits above the entry. A year heading where the year changes (Type; 20 pt above it, 2 pt below), so the column never needs a year. Hairlines between lines. A tap opens Edit (a `Button`, B12); the context menu keeps Edit and Delete (I3). VoiceOver reads "Text, evening, Nov 21, 2025, note", with the year when it isn't this year. Empty: "No connections yet" in `secondaryText` body. |
| For next time | The heading "For next time", then the bold ink "P.S." (hidden from VoiceOver) and the note in New York italic, top-aligned 12 pt apart, between `separator` hairlines 14 pt above and below; no fill. The same inline field and autosave as before, 3-6 lines, placeholder "What to talk about next time" in `secondaryText`. |
| Log button | A full-width ink capsule, `controlSize(.large)`, 24 pt from the screen's sides and 8 pt above and below, in `safeAreaBar(edge: .bottom)` so scrolled content gets the system scroll-edge effect behind it (through `personDetailBottomBar`; the phase A prototype's `safeAreaInset` left no backdrop at AX5). No Dynamic Type cap; the label wraps to two lines at most (`lineLimit(2)`; the phase A prototype capped it at AX2). Needs iOS 26 (R1.1). |
| Pinned bars | Onboarding's actions and the paywall footer sit on a solid ground in their page color, with a 0.5 pt `separator` hairline on top at accessibility sizes, where scrolled text otherwise shows through the labels (`AOStepLayout`, `AOPaywall`). |
| Toasts | One surface for success, Undo and error (P7): `regularMaterial`, corner radius 22 (a capsule can't hold two lines at accessibility sizes), a 0.5 pt `separator` hairline, shadow black 12%, radius 12, y 4. 16 pt from the screen's sides; 16 pt leading padding, 4 pt trailing. At the bottom: 8 pt above the tab bar on Home and Contacts; on person detail 74 pt above the safe area, clear of the Log button (capsule 50 + 2 x 8 + 8). The message in `text` subheadline, an outline symbol in `secondaryText`, the action in ink semibold with a 44 pt target, a 44 pt close. At accessibility sizes: the message, then the action, then close (`LGToast`). Every toast is announced to VoiceOver when it appears (message, then the action's title); while VoiceOver runs, errors and toasts with an action stay up 10 s (#443). |
| Log sheets | The log sheet opens with a header row: a 36 pt stamp, 14 pt, then the name (Edit connection adds its date, read-only). The bulk log sheet leads its content with the title (New York title2 semibold, wraps), because "Edit this catch-up" beside "Save changes" truncates in the bar even at the default size; `navigationTitle` stays for VoiceOver and the app switcher, hidden from the bar with `toolbar(removing: .title)` (iOS 18). Then "3 people" as the section label over the chips (Stamp spacing). |
| Method picker and Notes (P14, #459) | Text, Call and In person as content-sized choices: an outline glyph (title3) over the word (subheadline), the selection in ink with a check and semibold, no box, 44 pt targets. "More" is a `Menu` of FaceTime, Email and Other; a chosen one shows on that choice. When the four don't fit one row (from `isAccessibilitySize`, or a narrow phone at XXX Large), they become full-width rows, glyph and word on one line, the More row with `chevron.up.chevron.down`. Then the date (not on Edit connection, I3) and time of day. Notes is its own section: the header "Notes", the field at least 3 lines with the placeholder "What did you talk about?", and from 450 characters a "50 left" footer in `secondaryText` (one 500 limit, `TouchNotes`). The bulk sheet uses the same fields and picker; if every person is removed, its chips row says "No one selected". |
| Onboarding | A leading column, at most 420 pt wide (`OnboardingStepLayout.columnWidth`), 24 pt margins. The cancelled stamp as the hero, the app name in ink, the title ("Catch up more often." on Welcome, since #511), the description (two lines at most), the register sample (decorative, hidden from VoiceOver and at accessibility sizes), and Get started pinned at the bottom. Every step (#464): blocks 28 pt apart; the primary is an ink capsule pinned in `safeAreaBar(edge: .bottom)` at the same place on every step, secondary actions stack above it as ink plain buttons (leading, 44 pt tall, 4 pt above the primary); at accessibility sizes the hero hides, only the primary stays pinned and the secondaries scroll after the description. Steps after Welcome show one 44 pt uncancelled stamp. On the last step, once the finish runs (not while the system prompt is up), the primary gives way to a `tertiarySystemFill` capsule with a spinner and "Finishing setup". The usage stats step (#570), just before notifications, has no primary: its two answers are the same full-width bordered capsule in ink, 8 pt apart, so neither is suggested. Both are pinned at every text size, and their labels fit one line at AX5 so they stay the same height. |
| Onboarding picker and choice steps (P23, #465) | Plain `List`s on paper with 24 pt row insets and hairlines from the content's leading edge. The question is the first row: New York largeTitle in `text`, no hairline. Picker rows: the system edit-mode check in ink, a 24 pt stamp in the color the import stores (`AvatarColors.stableHex(for:)`, so the stamp matches on Home), 14 pt, the name in New York title3 semibold; letter headers in `sectionLabel`, `secondaryText`. The counter ("4 of 12 free") and Continue stay in the system bottom toolbar; the cap notice sits on paper with a top hairline, its "See Pro" an ink plain button. Choice rows: the name in New York, the menu value in ink; "Set all" in `sectionLabel`. Empty address book and nothing shared use the step layout with Continue pinned; "Add people" is a bordered button under the text. |
| Fresh start (P13, #465) | The step layout in a full-screen cover: "Welcome back" or "Feeling behind?", the body, the three facts as plain lines, "Not now" as an ink plain button above the pinned "Start fresh". "Start fresh" still confirms first. |
| Sheets, Settings, paywall | System grouped lists and sheets, with the ink tint. Settings rows put their glyph in a 28 pt column (Iconography). The paywall pins its purchase block in `safeAreaBar`. At accessibility sizes the status line, the price and the license line stay pinned, so Ask to Buy's pending message and the license are always in view, and the one-time line and Restore scroll with the pitch (P24, I54, #563). |
| Paywall (P24, #466) | System background, 24 pt margins. The hero in New York largeTitle bold (the visible heading; "Keep In Touch Pro" is the navigation title for VoiceOver, removed from the bar). Feature rows as `InfoLabel`s (outline symbols in `secondaryText`), then "Plus backup import...", then "No ads, no account, no cloud." The pinned block, all on the leading edge: one status slot in `secondaryText` subheadline directly above the price (the purchase manager's message, or "Couldn't reach the App Store."), announced to VoiceOver when it changes; the ink capsule "Unlock Pro for $9.99" (`controlSize(.large)`, wraps rather than truncating); the license line, directly under the button and shown before any purchase (Cal. B&P 17500.6): "Buying Pro gives you a license to use it." in `text` subheadline then "License terms" underlined in ink, one link to Apple's standard license, 44 pt, read by VoiceOver before the button, set off from the gray fine print and never folded into it; the one-time line; Restore in ink. From `isAccessibilitySize` the last two move to the end of the scrolling content (Restore stays pinned while a status message shows), and the status and license lines stop growing at AX 2, so the block fits a 375 x 667 pt phone at AX 5 with nothing cut off (`LayoutOverflowTests`); the price has no limit. While something is in flight the ink button gives way to a `tertiarySystemFill` capsule of the same height with a spinner and words in `secondaryText` ("Loading price", "Purchasing", "Unlocking Pro", "Restoring purchases"); while Ask to Buy waits it shows the price there with no spinner. The mapping lives in `PaywallFooterContent`. |
| Contact Settings | A system `Form` on the grouped background, ink tint (P20, #463). Labels in `text`, values in `secondaryText`, sentence-case headers "Details" and "Tracking and notifications". Rows are `LabeledContent` in `SettingsValueStyle`: from `isAccessibilitySize` the value drops under the label. Editors (frequency, groups, New group, birthday, the date and time pickers) push inside the sheet's `NavigationStack`; only the paywall is a sheet on the sheet. Snooze is one row with a `Menu` ("3 days", "1 week", "2 weeks", "Pick a date"); an active snooze reads "Snoozed, Until Dec 21" with a full-height "Remove snooze" row in ink, as do "Clear reminder date" and "Restore defaults". A locked row's value is "Pro" in `secondaryText` with the lock as a supplement; VoiceOver says "Pro feature". A value already set stays visible and clearable for a free user (I53). Group manager: a color dot, the name in `text`, an ink check; empty, "No groups yet." and "New group". |
| Settings (P25, P26, #467) | A system grouped list. People leads with Add from Contacts, then Frequencies, Groups, Paused and Snoozed; "Reset last contact dates…" sits alone in the next section, its footer "Everyone starts fresh from today. History is kept.", its confirmation unchanged (I19). In General, an "Avatars" menu picker (Stamps, Circles; `person.crop.circle`) sits directly under Appearance, built the same way and free for everyone (#518). A "Show nicknames" toggle follows it, on by default, free for everyone (#521). Labels in `text`, glyphs in `secondaryText` (Iconography); ink only on what is tappable (toggles, picker values, Export and Import). Sub-settings that open a picker (Reminder time, Digest day) read as a label in `text` and a value in `secondaryText` through `SettingsValueStyle`, so at accessibility sizes the value drops under the label. Footers are one sentence: "Backed up with your device. Exports save to Files.", "Analytics never include names." Data & privacy ends with "Erase all data…" (`trash`), alone in its section, in system red, with the footer "Removes everything in Keep In Touch. Your Contacts app isn't changed." (#536). The About footer is one leading line, the version. Pushed editors and sheets use inline titles. Import preview: counts in `text` with outline symbols, touch events called "connections", brick only on the skipped line; new groups as `GroupNameLabel`. |
| Manage lists (P28, #468) | Frequencies: the name in `text`, then "Every 7 days, 2 people" in `secondaryText`; "Default" trails in `secondaryText` on the effective default only (`Cadence.effectiveDefault`: the first in display order, flagged or not, so one always exists and can't be deleted; its editor shows "Default frequency" instead of the toggle). Groups: `GroupNameLabel` (an 8 pt color dot, the name in `text`), the count trailing in `secondaryText`. Both put the trailing detail under the name at accessibility sizes (`SettingsValueStyle`). One add pattern: a toolbar `Button("Add frequency", systemImage: "plus")` and "Add group". Paused and Snoozed: `ManageStampRow` (the 36 pt stamp, 14 pt, the name in New York title3 semibold; Snoozed adds "until Dec 20" in `secondaryText`, the year only when it isn't this year). Empty lists use `ContentUnavailableView` ("No one is paused.", "No one is snoozed.", "No groups yet." with New group), and Edit and the bulk bar hide while a list is empty. Titles "Paused" and "Snoozed", inline; the resume date sheet is titled "Last connection". |
| Stats | One grouped list, no cards (P29, #469): the range picker with its footer, "Pace by frequency", then "How you showed up". A pace bar (`PaceBar`) is an ink fill 6 pt tall on a `tertiarySystemFill` track (`DS.Colors.barTrack`), spanning 0-150% of the target (`StatsPace.scale`), with the target a 1.5 pt `secondaryText` mark 14 pt tall at 100%. Each frequency: the name and a word in `text` ("Behind", "On pace", "Ahead", from the rounded percentage), then the bar and the percentage in tabular digits, at least 44 pt wide. No status color. A frequency the range can't measure shows its name in `secondaryText`, and the section footer says why ("Quarterly needs the 90-day range."); one with no people reads "No one yet". Methods: a ranked list of method words with ink bars relative to the top method, footer "55 connections in the last 30 days." At accessibility sizes the name, bar and value stack. |
| Widgets | Paper background through `containerBackground(_:for:)`, in both theme paths. Small up to 2 rows, medium up to 3. A row is a 28 pt stamp, 8 pt, then the name on one line over the due words. 16 pt content padding (`SY.widgetPadding`); the corners are the system's (the prototype draws 22 pt, `SY.widgetRadius`). Type stops growing at AX1 (`dynamicTypeSize(...accessibility1)`); from accessibility sizes the small widget shows one person with no stamp, its due words on up to 3 lines, and the medium 2 rows (P31). Since #470: one row view (`WidgetRowView`): the name in New York headline semibold on one line (the short name when the full one won't fit), the due words in SF Pro footnote ("5 days past due", "Due tomorrow", "Birthday in 3 days"), brick only on past-due words; one VoiceOver element per row, "Kate Bell, 5 days past due". No count, header meta or chips. Caught up and the other empty states are leading words with no glyph. The Birthday medium leads with "Birthdays" and an outline cake. A locked widget names itself ("Birthdays", "With Pro", an outline lock). In accented (tinted) and vibrant modes a stamp draws as its perforated outline with the initials, and the name and stamp zones are `widgetAccentable()`; the due words carry status there, not color. The Theme setting's forced scheme on widgets is the one forced-scheme exception in the app. |
| Walkthrough card | A paper card with a 0.5 pt `separator` hairline, corner radius 41 (its 50 pt capsule sits 16 pt in: 25 + 16), 16 pt side padding (`AO.cardRadius`, `WalkthroughStepCard.cornerRadius`; #471). Top to bottom: a system `ProgressView` in ink (VoiceOver "Tour progress", "Step 2 of 13"), the title in New York title2 semibold and the body in `secondaryText`, both leading; the ink "Got it" capsule (`controlSize(.large)`); "Skip tour" in ink at 44 pt. Only the dim ignores the safe area. The card's height is measured (`onGeometryChange`), and it sits 12 pt from its target on the side with more room (`WalkthroughLayout`), at most 420 pt wide within the 24 pt margins. At accessibility sizes it spans 16 pt margins, anchors to the half away from its target, and its text scrolls within 34% of the screen. |
| Spacing | `DS.Spacing`: 2, 4, 8, 12, 14, 16, 24, 32, plus 28 between detail blocks and quick actions (`DS.Spacing.block`, from the prototype's `AD.blockGap`). |
| Corners | Concentric: an inner radius is the outer radius minus the padding between them. Buttons are capsules. Inside sheets and glass, inner shapes use `ConcentricRectangle` so they follow the container (iOS 26). The stamp has perforations, not a radius; its field has 0.04 x stamp width. Toasts take 22 and the walkthrough card 41, both above; widget corners are the system's. Nothing else is rounded. |
| Touch targets | At least 44 pt: quick action labels (frame plus `contentShape`), the birthday line, Resume, Link to Contact, Remove, chips. |
| Resized windows | iOS 27 resizable windows and iPhone Duo: open, settled under epic #377 (`tasks/research/ios27-duo/`). |

### Stamp sizes

Height is 1.2 x width everywhere.

| Context | Width at Large | Scaling | Cap | Source |
|---|---|---|---|---|
| Home and Contacts rows | 36 | `@ScaledMetric(relativeTo: .body)` | 52 | prototype |
| Paused and Snoozed rows; the log sheet header | 36 | as rows | 52 | `ASSnoozed`, `LGLogSheet` |
| Person detail, cancelled | 64 | `@ScaledMetric(relativeTo: .title)` | 96 | prototype (`ADDetail`) |
| Onboarding hero, cancelled | 72 | fixed, decorative | | prototype |
| Onboarding later steps, not cancelled | 44 | fixed, decorative; the same on every step | | `AO.stepStamp` |
| Onboarding register sample | 30 | fixed, decorative | | prototype |
| Onboarding contact picker rows | 24 | fixed | | `AO.pickerStamp` |
| Widgets | 28 | fixed | | `SYWidgetStamp` |
| Recent-group chips (select mode) | 24 | fixed | | Q6: beyond H2's four surfaces, these replaced the last of the round avatars |
| Bulk log sheet chips | 36 | fixed | | Brad's sign-off on PR-8 (2026-12-16): at 24 the remove badge covered most of the stamp |

### Stamp spacing

Brad on the Round 2 prototype: "The spacing on the stamps looks awful." These values fix it, and the X that removes a stamp moves to its top corner, as on a standard avatar. Brad signs off on a spacing sheet in the stamp PR before any screen uses stamps (`tasks/plans/2026-12-15-redesign-implementation.md`, Decision 5).

| What | Value | Source |
|---|---|---|
| Field inset | 0.12 x stamp width on every side, so the field is 0.76 x 0.96 of the stamp's width; field corner 0.04 x width | prototype (`AFStamp`) |
| Initials | SF Pro Compressed bold at 0.6 x stamp width (about 0.8 x the field's width), centered in the field, one line, kept inside the field less 0.06 x stamp width a side with `minimumScaleFactor(0.5)`. A typical pair ("KB") then spans about 62% of the field's width and its capitals about 44% of its height; "WW", the widest Latin pair, shrinks to about 0.9, and two CJK characters to about 0.5. | new: at 0.42 the pair spanned 44% and the capitals 31% |
| Stamp to its text in rows | 14 pt: register rows, Paused and Snoozed, the log sheet header, the onboarding picker and register sample | prototype |
| Stamp to its text in chips and widgets | 8 pt | prototype (`AHRecent`, `SYWidgetRowView`) |
| A stamp beside a 2-line name | The stamp's top sits level with the cap height of the name's first line and stays there as the name wraps: `HStack(alignment: .firstTextBaseline)`, with the stamp's guide at its top plus the name font's cap height. Never centered on the name block. | new: the prototype's `padding(.top, 2)` matches only at the default size |
| At accessibility sizes | The stamp sits above the name block, leading-aligned, 8 pt above it | prototype |
| Select check to stamp | 14 pt | prototype (`AHRegisterRow`) |
| Detail title block to the cancelled stamp | at least 12 pt, measured to the postmark ring, which hangs off the stamp's leading side | prototype (`ADDetail`) |
| Adjacent stamps in a recent-group chip | 6 pt apart (0.25 x 24), never overlapping; at most 3 stamps | new: the prototype's 3 pt let the perforations touch |
| Recent-group chip | A capsule at least 44 pt tall with a `separator` hairline: 14 pt from its leading end to the first stamp, 8 pt from the last stamp to the names, 14 pt trailing; stamps centered vertically | prototype (`AHRecent`), with the leading 10 pt widened: at 10 the first stamp's corner sat about 3 pt from the curve, at 14 about 5.5 |
| Several people on one birthday (widgets) | Up to 3 stamps, 0.25 x the stamp's width apart, never overlapping. In the small widgets they take their own line above the name, so three stamps (98 pt at 28) never squeeze it. | new (#450): the round coins overlapped, stamps don't |
| Bulk log sheet chip | A column 88-104 pt wide: 10 pt of room above the stamp for the remove badge, the 36 pt stamp centered, 6 pt, then the short name (the nickname when shown, otherwise the first name; #521) (subheadline, centered, up to 2 lines). Chips 8 pt apart, inside the row's 12 pt inset. | prototype (`LGBulkSheet`), with the badge moved to the corner |

**The remove badge.** For any stamp a person can remove. That is only the bulk log sheet's chips; recent-group chips and the onboarding picker select people, they don't remove them.
- `xmark.circle.fill` at 16 pt, palette rendering: the xmark in `paper`, the circle in `secondaryText` (5.9 / 7.9:1 between them; the circle 6.2 / 7.0 against the sheet's rows). A 1.5 pt ring in the chip's ground (`secondarySystemGroupedBackground`) separates it from the stamp's edge. Neutral, never red or brick: taking someone out of a batch isn't destructive.
- Centered on the stamp's top-trailing corner, as iOS badges an avatar: half over the stamp, half outside. On the 36 pt bulk stamp it covers the border and the field's empty corner and clears the initials (signed off 2026-12-16; at 24 pt it covered most of the stamp).
- A 44 x 44 pt hit area centered on the badge (`frame` plus `contentShape(.rect)`). In a chip at least 88 pt wide it stays inside its own chip.
- VoiceOver: a button labeled "Remove Kate Bell" (the shown name: the nickname when Show nicknames is on, #521). The stamp stays hidden.
- Never beside the stamp. At accessibility sizes the chips become a list of shown names with no stamps; each name's remove button is the same badge at the row's trailing edge, with the same label and hit area. Past 220 pt the list scrolls, so a large batch never pushes the log form off the sheet (#450).

## Iconography

- SF Symbols, outline, regular weight matched to the label's text style, monochrome. Names used on two or more screens live in `UI/Symbols.swift`. Ink only when tappable; `secondaryText` when informational. Retire the `.fill` glyphs: `DS.touchMethodIcon`, `exclamationmark.triangle.fill` on detail, `birthday.cake.fill` in the Birthday widget, `checkmark.circle.fill` in Fresh start.
- In use: `gift` (birthday), `birthday.cake` (birthday settings and widget), `moon.zzz` (snoozed), `pause.circle` (paused), `message`, `phone`, `video`, `envelope` (quick actions), `person.2` (people), `line.3.horizontal.decrease` (filter), `checkmark.circle` (Log swipe), `exclamationmark.triangle` (contact unavailable). The ledger uses method words, not glyphs.
- Filled glyphs that stay: the system tab bar's selected state (P34), the select-mode check (`checkmark.circle.fill`, Layout) and the stamp's remove badge (`xmark.circle.fill`, Stamp spacing).
- Filter: `line.3.horizontal.decrease` always. With filters on, an ink capsule count at the glyph's top-trailing corner, offset 9 pt across and 8 pt up: caption2 bold, `monospacedDigit()`, in `onInk`, at least 15 x 15 pt, 4 pt side padding (`SYFilterBadge`). The button's accessibility value says "2 filters on". No filled circle.
- Settings rows: the glyph in `secondaryText` in a 28 pt column (`AS.iconWidth`), so titles share one edge. At accessibility sizes the column hides, so titles such as "Frequencies" keep the row's width instead of breaking mid-word. A one-word title still wider than the row ("Notifications" at AX 5) stays on one line and shrinks, down to 0.75 (`lineLimit(1)`, `minimumScaleFactor`, as section labels do; #513); titles with spaces wrap between words.

**The stamp** (from `DLStamp`, `DLPerforated` and `HYStamp`): a `PerforatedEdge` shape with semicircle notches at a pitch of 0.2 x width and a radius of 0.065 x width, filled with `stampPaper` and stroked with `stampEdge` (max(0.75, 0.022 x width) pt). Inside, a field inset 0.12 x width: the contact photo when there is one (aspect fill, clipped to the field), otherwise the person's muted field color with initials (Color, Stamp fields; sizes and gaps in Stamp spacing). Hidden from VoiceOver.

**Names and nicknames (#521).** Settings, General, Show nicknames (default on, App Group defaults key `showNicknames` via `NicknameDisplayStore`, reaching views through `\.showsNicknames`) decides which name a person shows. On, the nickname is the name everywhere a person's name appears: rows, person detail title, chips, toasts, VoiceOver labels, notifications, widgets and Siri titles. Off, the full name shows everywhere. No separate nickname line or alias phrasing in either mode. Person detail keeps the full name as a meta line under the title when a nickname is shown. Short slots (the Home greeting, widgets, grouped notification previews) use the nickname when shown, else the first name. Unchanged by the setting: sort order (full name), the initials on stamps and circles, search (matches both), export and import, and Contacts-framework pickers that list people not yet in the app.

**Circle mode (#518).** Settings, General, Avatars switches every person avatar between stamps (default) and circles; the choice lives in App Group defaults (`AvatarStyleStore`, key `avatarStyle`) and reaches views through `\.avatarStyle`, so the app redraws live and widgets reload. A circle has diameter = the stamp's width, centered in the stamp's 1.2 x slot, so rows, chips and spacing do not change. Same field colors, initials and photo, same shadow; no perforation, paper or edge stroke. Person detail shows the circle with no postmark and no cancellation lines. Widgets in tinted modes draw a circle outline in place of the stamp outline. The onboarding stamp stays a stamp in either setting.

**The postmark** (from `DLPostmarkView` and `DLCancelLines`): a double ring in ink (outer stroke 0.035 x size, inner 0.018 x size, inset 0.09 x size), the method above a short rule and the date below, rotated -9 degrees, with three wavy cancellation lines. It appears only on person detail (H3), cancelling the stamp: ring size 0.85 x stamp width, the stamp shifted 0.5 x stamp width to the trailing side, the ring's top at 0.62 x stamp width, so the ring sits over the stamp's lower leading edge and the lines run across the stamp and off its trailing edge. Content: the newest `TouchEvent`'s method and date, "TEXT" over "NOV 21". The date is month and day for a touch this calendar year and month and year for an earlier one ("NOV 2025"; `AF.postmarkDate`). After a fresh start, which writes no event (I19), the postmark still shows that newest real touch, though its date disagrees with the days column until the next log (Q1). Nothing logged: no postmark. Hidden from VoiceOver; the status body carries the same facts. Shipped in #454 (`PostmarkView`, `CancellationLines`, `CancelledStampView`; content from `PostmarkContent.newest(in:)`) on the centered hero; the leading title block with the stamp trailing shipped in #461.

Production names drop the `DL` prefix (`StampView`, `PerforatedEdge`, `PostmarkView`, `CancellationLines`) and live under `Shared/` so the widget can draw stamps.

**App icon (H5):** an envelope whose flap reads as a tick, cream `#F4F1EA` on ink `#1F3B63` (10.0:1). Geometry, from the fixed `EnvelopeTick` in `DLIcons.swift` on `design-lab`, as shares of the canvas: the envelope is a rectangle from 17.6% to 82.4% across and 35.3% to 78.8% down; the tick's short arm starts exactly at the envelope's top-left corner; its vertex sits 40% across and 72% down the envelope; its long arm passes exactly through the top-right corner and runs on past it by 22% of the vertex-to-corner length. Stroke 5.9% of the canvas, round caps and joins. Built as an Icon Composer `.icon` (at `StayInTouch/StayInTouch/AppIcon.icon`, replacing `Assets.xcassets/AppIcon.appiconset`): an ink background and the mark as flat cream layers, the envelope and the tick, no baked gradients or shadows. Dark: cream on `#0E1014` (16.9:1). Tinted and clear are the system's; the mark is one color, so it survives them. The glass is one group with combined lighting, so the tick and the envelope read as one shape with no seam where they cross, and otherwise Icon Composer's defaults (neutral shadow 0.5, translucency 0.5); the layers are SVGs drawn from this geometry. Validate with the `compose-app-icon` skill; Brad judges the glass on a device (issue #389). Reference render: `docs/screens/2026-12-15-design-audit/hybrid/icon-letterbook-tick.png`.

## Motion

See `design/motion.md`. The one signature moment (H4): after a touch is logged from person detail, the postmark lands on the stamp with a bounce-0 spring of about 0.3 s and an impact haptic. With Reduce Motion on, the new postmark cross-fades in; the haptic stays. In the prototype the status body reflowed about 22 pt during the landing as its words changed; animate the status block's layout with the same spring or reserve its height, so nothing below it jumps (`DLAfterMotion`, not yet settled which).

## References

See `design/references/`. Each screen is listed with what to take and what to ignore. None are captured yet.

## Verify before done

- A `#Preview` for each state above (Home, detail, onboarding, widgets), fed with worst-case real strings: the long-name fixture with its nickname, a three-digit days column, a touch from last year, a person never logged, unavailable, paused, snoozed, birthday today.
- Each state rendered with `RenderPreview` in light, dark, AX3, AX5 and Increased Contrast, and with Bold Text set through `.environment(\.legibilityWeight, .bold)`. Home and detail also on iPhone 17e (390 pt) and iPhone 18 Pro Max (440 pt).
- Onboarding descriptions: two lines at the default size on iPhone 18 Pro, read from the render.
- The contrast snippet rerun for any new or changed token.
- Each changed flow recorded under motion.md rule 12; the signature moment also with Reduce Motion on.
- Widgets on tinted and clear home screens.
- The deployment target is iOS 26 (R1.1, #445). iOS 26 APIs (`safeAreaBar`, `ConcentricRectangle`, glass) are used directly, with no `#available` fallbacks.
- Before touching a screen, re-read its [UI-ADJACENT] invariants (I2, I4, I5, I7, I17, I22, I27, I42, I49, I53, I57). Full unit suite green.

## Voice

Plain, short and true. Sentence case everywhere, buttons included ("Log a connection", "Get started", "Add from Contacts"). No exclamation marks, no emoji, no em dashes, no "oops". No `A · B · C` meta strings: the ledger reads "Text, morning", not "Text · Morning". Digits, not spelled-out numbers.

| Meaning | Words | Not |
|---|---|---|
| Overdue bucket, due today included (I23) | Section "Reach out"; Home headline "3 people to reach out to" or "Reach out to Kate."; rows say only "3 days past due" or "Due today", and their VoiceOver labels keep "reach out"; detail "Time to reach out."; widgets "5 days past due" | "Your turn". "Say hello" (#449, rolled back 2026-12-16). "Overdue" in app copy. Siri phrases and intent titles keep "overdue" (I58). |
| Due soon | "Coming up"; "Due tomorrow"; "Due in 3 days" | "This week" |
| On track | "Later"; "Due in 12 days"; detail "Next due Jan 13." | "All good" (#395) |
| Last touch | "Last in touch 3 weeks ago, by text" | "Last talked" |
| Days column | "9" over "days"; "–" when nothing is logged | a number from the cadence anchor (I27) |
| Logging | Button "Log a connection" (since #449; matches the Siri phrase) | renaming the notification action "Log Connection" (I59) |
| Paused, snoozed | "Paused"; "Tracking paused."; "Snoozed"; "Snoozed until Jan 13." | |
| Birthdays | "Birthday Jan 13"; "Birthday today"; "Anna's birthday is today." | |
| Notes for next time | Heading "For next time", the note after a "P.S." mark; placeholder "What to talk about next time" (since #462; before, "Notes for next time" and "What to talk about") | |
| Quick actions off | "No phone number or email in Contacts.", "No phone number in Contacts.", "No email in Contacts."; VoiceOver hints the same, or "Contact unavailable", or "Not linked to Contacts" | "on file" |
| Unsaved changes (P16) | While an editor sheet differs from how it opened, swipe-down is held and Cancel (or Back, in a pushed editor) asks with a dialog: "Discard changes" in system red, "Keep editing". Add from Contacts follows it from the first person picked, through the frequency and last-connected steps | discarding typed notes, edits or picked people without asking |
| Removing a person (P21, I17) | More menu "Remove from Keep In Touch"; then a confirmation dialog titled "Remove Kate Bell?" with the message "This removes them and their history from Keep In Touch. You can undo for a few seconds." and the action "Remove from Keep In Touch" in system red; then the toast "Removed Kate Bell" with Undo | removing without the confirmation |
| Erasing everything (#536) | "Erase all data…", then an alert titled "Erase all data?" with "Type "goodbye" to erase everyone, your history, notes, groups and settings. This can't be undone. Your Contacts app isn't changed." (with Pro: "Your Contacts app and Pro stay as they are.") over a text field. The instruction leads, so it shows above the keyboard at the largest text size. "Erase all data" in system red stays off until the word is typed (any case); "Export first" (straight to the share sheet with the JSON backup) and Cancel always work. The one place the app asks for a typed word; then Welcome, with "All data erased." for VoiceOver. If it fails: "Couldn't erase your data. Nothing was removed." | "Reset" (it means last contact dates); an Undo it can't honor |
| Data can't be opened | An alert at launch. "Data update required": "Your data couldn't be loaded. You can reset the app to start fresh, or cancel and email kit@slavins.co for help.", with "Reset app data" in system red and Cancel. When the build is missing the App Group (#550), a reset can't help: "App update required", "This version can't open your data. Update the app, or email kit@slavins.co for help.", with OK only | Reset when the next launch would lose what was entered; a promise that the data is safe |

**Onboarding copy (H6).** Each description fits in two lines at the default text size on a 6.3-inch iPhone (iPhone 18 Pro, 402 pt wide, so a 354 pt column inside the margins). That is about 90 characters of plain English. Line counts below were measured with CoreText (SF Pro 17 pt, iOS body tracking); the render decides.

| Screen | Before the redesign (lines) | New (lines) |
|---|---|---|
| Welcome title | "Whose turn is it to reach out?" | "Catch up more often." (since #511; the description below is unchanged) |
| Welcome | "Remember to reach out to the people who matter." (2) | "Remember to reach out to the people who matter. All of it stays on this phone." (2; since #487) |
| Contacts permission | "Keep In Touch reads names, nicknames, companies, birthdays and photos from your contacts, and looks up phone numbers and emails when you reach out. Your contacts are never sent to us." (5) | "Names, birthdays and photos come from Contacts. They never leave this phone." (2; "Your contacts never leave this phone." ran to three lines in the render), then the footnote below |
| Notifications | "Keep In Touch reminds you when someone is due for a hello. You can change this anytime in Settings." (3) | "A nudge when it's time to reach out. Change it anytime in Settings." (2) |
| Usage stats (#570) | none | "Which features you use and how often. Never names, contacts or notes." (2), then the footnote below |
| Contacts required, can ask | "Your list is built from the people in Contacts. Allow access, or try the app with sample data first." (3) | "Your list starts from Contacts. Allow access, or try it with sample data first." (2) |
| Contacts required, after a denial | "Your list is built from the people in Contacts. Turn on access in Settings, or try the app with sample data first." (3) | "Your list starts from Contacts. Turn on access in Settings, or try sample data first." (2) |
| Contact picker, some shared | "You chose to share only some contacts. Add the people you want to keep in touch with." (2) | "You shared only some contacts. Add the people you want to keep up with." (2) |
| Contact picker, none in Contacts | "There is no one in Contacts yet. You can add people later." (2) | Under the new title "No one in Contacts yet": "You can add people later from Settings." (1; the old first sentence repeated the title) |

- The Contacts permission step carries one footnote under its description, SF Pro footnote in `secondaryText`: "Phone numbers and emails are looked up when you open someone's page, and never stored." (Q4, reworded in #614: the page reads them to know which actions to offer)
- The usage stats step (#570) carries one too: "Sent with device and app details, such as model, language and time zone, and a scrambled install ID. Change this anytime in Settings."
- The UI launch test passes on the Home tab button or the "Get started" button (I60; since #456, when Home lost its visible title).

**Notifications (P33).** The same rules: no emoji, no "!", no em dashes, bodies under about 80 characters, and a body never repeats its title. The templates follow them since #449. Every template has a nameless version for hidden names (I41); the action title "Log Connection" and every identifier stay (I42, I59).

| Notification | Title | Body | Names hidden (I41) |
|---|---|---|---|
| Past due, one person | "Reach out" | "Time to catch up with %@." or "Time to reach out to %@." | "Time to reach out to someone." |
| Past due, several | "Reach out" | "%d people are due, including %@." | "%d people are due." |
| Due today; due soon | "Due today"; "Coming up" | the same bodies | the same |
| Combined; weekly digest | "Your connections today"; "Your week in touch" | the same bodies | the same |
| Birthday | "Birthday today"; several "Birthdays today" | "%@'s birthday is today."; "A and B have birthdays today."; "A, B and 2 others have birthdays today." (plurals per B5) | "Someone's birthday is today." |
| A Feb 29 birthday in another year | "Birthday today" | "%@'s birthday is Feb 29. Today stands in for it this year." | "A Feb 29 birthday is observed today." |

## Open questions for Round 2 (answered 2026-12-15)

1. **Postmark after a fresh start.** Fresh start sets `lastTouchAt` to now without writing an event (I19), so `lastTouchMethod` belongs to an older touch. Take the postmark from the newest `TouchEvent` (true to the ledger, but its date disagrees with the days column), or from the headline fields (agrees with the days column, but prints a method on a day nothing happened)? **Answered:** the newest `TouchEvent`; a postmark records a real touch (Iconography, the postmark).
2. **Group names on register rows.** The old rows listed groups after "Last talked"; the register row has no place for them, and Home search matches group names (I18), so a search by group shows rows with no visible reason. A secondary line always, or only while searching? **Answered:** only while searching or filtering by group (Layout, Register).
3. **Stamp field palette.** The eight avatar colors are saturated (`#FF6B6B`, `#FFD93D`) beside one ink accent. Keep them for telling people apart, or mute them toward paper? **Answered:** muted toward paper, with the eight hues kept distinct (Color, Stamp fields).
4. **The Contacts disclosure.** The two-line permission copy drops "looks up phone numbers and emails when you reach out". Where does that sentence live: a footnote on the step, or only the system prompt's usage string? **Answered:** a one-line footnote on the Contacts step, "Phone numbers and emails are looked up only when you reach out." (Voice, onboarding copy; since #614 it says when the page opens).
5. **Due today in brick.** H1 says past-due lines; this spec also colors "due today" because I23 puts it in the overdue bucket and it needs attention today. Confirm. **Answered:** brick; due today is in the due bucket (I23).
6. **Stamps beyond H2's four surfaces** (select-mode chips, recent groups, bulk log sheet) and **widget type**. **Answered:** stamps go beyond H2's four surfaces, 24 pt on recent-group chips and 36 pt on the bulk log sheet (Stamp sizes, Stamp spacing); widgets set names in New York and due words in SF Pro (Type).
7. **Days-column weight** (P10). **Answered:** the number in `secondaryText` regular, so the brick status line leads (Type, Color).
