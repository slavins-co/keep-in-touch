# Keep In Touch design

The entry point for how Keep In Touch looks, reads and moves. Read it before any UI change. Motion rules: `design/motion.md`. Reference screens: `design/references/`. What must not change: `design/audits/2026-12-14-invariants.md` (the I-numbers below). The decisions behind this file are rows R1.1-R1.3, H1-H6 and P4 of `tasks/plans/2026-12-14-design-audit.md`. Prototype: `StayInTouch/StayInTouch/DesignLab/DLHybrid.swift` on `design-lab` (DEBUG only, never merges); renders in `docs/screens/2026-12-15-design-audit/hybrid/`.

**Purpose:** convey, then act. Home answers "whose turn is it to reach out?" The main action is logging a touch. Everything else (settings, stats, paywall) is quieter.
**Mode:** working, with an editorial voice. Apple restraint: one accent, color only for past due, system controls. The editorial part is the serif, the register and the stamps.

**The idea:** a letter book, the ledger a correspondent kept of letters sent and received, where the only question is whose turn it is to write. Each person is a postage stamp on its pages, and the latest touch cancels that stamp with a dated postmark. From the Letter book direction: the register instead of cards, New York for names, headlines and dates, a days column, the ledger in history. From the Postmark direction: the perforated stamp in place of round avatars, and one postmark, on person detail.

Precedence: Brad's words, then `~/.claude/rules/design.md`, then this file, then any skill. A UI change this file doesn't cover updates it in the same PR. A change to a behavior or a UI flow goes to Brad in its own artifact first (R1.2).

Labels used below: "today" is what `main` ships (`bd4f80d`). "Proposed, Round 2" is new in this spec and not covered by H1-H6; Round 2's review pages settle it. Anything unlabeled comes from H1-H6 or the phase A prototype.

Worked example: `~/Developer/slavins-co/package-tracker/design/DESIGN.md` (Inbound).

## States

One headline per state, in plain words; color comes after the words. Brick (`pastDue`) appears on past-due lines only. "Past due" means the overdue bucket, which includes due today: the status function counts `daysUntilDue` <= 0 as overdue (I23).

### Home

| State | Headline | Primary info | Secondary info | Status color |
|---|---|---|---|---|
| Someone past due | "Your turn with 3 people." (proposed, Round 2; today "3 people to reach out to") | "Your turn" rows: "Your turn, 3 days past due" or "Your turn, due today" | Subline "2 more coming up soon" (today) | Brick on each past-due row's status line. Not on the headline. |
| Due soon only | "2 people coming up soon" (today) | "Coming up" rows: "Due tomorrow", "Due in 3 days" | none | no |
| Nobody due | "Next up: Kate Bell, in 4 days" (today) | "Later" rows: "Due in 12 days", "Snoozed" | none | no |
| Caught up | "All caught up." (today) | "No one needs a nudge today." | "Later" rows | no |
| Searching or filtering | no headline (today) | matching rows | | no |
| No one tracked | "No people yet" (today) | "Add the people you want to keep in touch with." | Add from Contacts | no |
| Filter matches nobody | "No matches" (today) | "No one matches these filters." | Clear filters | no |
| Search matches nobody | system search empty state (today) | | | no |
| Contacts denied, after Add from Contacts | alert "Contacts Access Required" (today) | "Enable Contacts access in Settings to import contacts." | Open Settings, Cancel | no |
| Fresh start | "Welcome back" or "Feeling behind?" (proposed, Round 2: today both end in "!" and use title case) | today's body | Start Fresh, Not Now | no |
| Row: birthday today | the name, then `gift` in secondary text | VoiceOver adds "birthday today" (today) | The subline may name it: "Anna's birthday is today." (proposed, Round 2) | no |
| Row: snoozed | "Snoozed" (today), in "Later" | | | no |
| Row: nothing logged | days column "–" | | | no |

- Caught up shows only when nobody is due, someone has a logged touch, no search or filter is on, and there is no Next up line, which in practice means everyone left is snoozed (`HomeViewModel.showsAllCaughtUpBanner`). It never claims the user reached out to anyone (I27).
- Sections: "Your turn" (proposed, Round 2; today "Reach out"), "Coming up" (today), "Later" (today). The prototype's "This week" is out: due soon comes from each cadence's `warningDays` (Quarterly warns 10 days ahead, and a custom cadence up to its frequency minus 1), so "this week" can be false.
- The days column counts calendar days since `lastTouchAt` only, never the cadence anchor (I27).
- Paused people are not on Home (I12). On the Contacts tab their row says "Paused".

### Person detail

| State | Headline (New York) | Body (SF Pro, secondary) | Stamp | Status color |
|---|---|---|---|---|
| Past due | "Your turn." (today "Overdue by 9 days" in red) | "9 days past due. Last in touch 3 weeks ago, by text." | cancelled by the latest postmark | Brick on the headline |
| Due today | "Your turn." (today "Due today" in red) | "Due today. Last in touch 2 weeks ago, by phone." | cancelled | Brick on the headline |
| Due soon or on track | "Next due Jan 13." (today's words) | "Last in touch 5 days ago, by email." | cancelled | no |
| Nothing logged | "Next due Jan 13." | "Not logged yet." (today) | not cancelled: no postmark | no |
| Paused | "Tracking paused." (today: a "Paused" line plus a gray "Tracking paused" banner) | Resume, in ink | cancelled | no |
| Snoozed | "Snoozed until Jan 13." (today) | the last-in-touch line | cancelled | no |
| Contact unavailable | "Contact unavailable" with `exclamationmark.triangle` in secondary text (proposed, Round 2; today black text on an orange fill) | "This contact may have been deleted or merged." Link to Contact and Remove, in ink. Quick actions disabled (I4). | initials, no photo | no |
| Birthday | a "Birthday Jan 13" line with `gift`, in ink, opens the editor (today); "Birthday today" on the day | | | no |
| No touches yet | the ledger says "No connections yet" (today) | | | no |

- "Last in touch" replaces today's "Last talked" (proposed, Round 2): a text or an email isn't talking. Method phrases: Text "by text", Call "by phone", In person "in person", Email "by email", FaceTime "on FaceTime", Other: no phrase. Siri's `loggedPhrase` strings are separate and stay (I60).
- Numbers are digits everywhere, sentences included ("9 days past due"). The prototype's spelled-out "Nine" is dropped so the body matches the days column.
- The subtitle reads groups, then the cadence by its own name: "Friend. Bi-Weekly." Cadence names are the user's data and can be renamed, so the prototype's "Every two weeks" isn't derived from them.

### Onboarding and widgets

| Screen | State | Headline | Primary info | Secondary info | Status color |
|---|---|---|---|---|---|
| Onboarding | Contacts denied | "Keep In Touch starts with Contacts" (today) | Description, two lines at most (H6; today's runs three, rewrite under Voice) | Allow Access or Open Settings; Try with sample data; Continue without contacts | no |
| Onboarding | Contacts partly shared | (step title, today) | "You shared only some contacts. Add the people you want to keep up with." (proposed, Round 2) | | no |
| Overdue widget | Caught up | "All caught up. No one needs a nudge today." (today, shared with Home) | | | no |
| Overdue widget | Nothing logged yet | "No one is due yet" (today) | | | no |
| Overdue widget | People to reach | none; the rows are the content | up to 3 rows: stamp, name, due words | birthdays fill free rows (I46) | Brick on past-due words only. Today's red and orange avatar rings go. |
| Birthday widget | | "Birthday tomorrow", "Birthdays today", "Birthday upcoming" (today) | "No birthdays this week" (today) | | no |
| Lock Screen widgets | | today's words; no stamps (monochrome and too small) | | | none; the ring's filled fraction carries status (I57) |

On tinted and clear home screens color collapses, so meaning lives in the words ("Your turn", "past due"), never in color alone (I57).

## Type

System faces only (P4): New York, Apple's serif, through `Font.Design.serif`, and SF Pro at its standard, Condensed and Compressed widths. Nothing is bundled, so no license file ships. Every text role uses a text style, so Dynamic Type works with no extra code. Sizes are at the default Large setting and at AX5, from the HIG's Dynamic Type table.

| Role | Face | Large size / weight | Text style (`relativeTo`) | AX5 | Notes |
|---|---|---|---|---|---|
| Home headline | New York | 34 bold | largeTitle | 60 | One sentence with a period. Hidden while searching or filtering. |
| Person name on detail, onboarding title | New York | 34 bold | largeTitle | 60 | |
| Detail status headline | New York | 22 semibold | title2 | 56 | "Your turn." in brick when past due. |
| Row name | New York | 20 semibold | title3 | 55 | Up to 2 lines; wraps, never truncates to "(…". |
| Days column number | New York | 22 regular, `monospacedDigit()` | title2 | 56 | "days" sits under it. |
| Ledger date | New York | 17 regular, `monospacedDigit()`, secondary | body | 53 | "Nov 21" in a 64 pt column. |
| P.S. mark, note for next time | New York | 17 bold in ink; 17 italic | headline; body | 53 | |
| App name on onboarding | New York | 17 semibold, ink | headline | 53 | |
| Home subline, detail body, onboarding description | SF Pro | 17 regular, secondary | body | 53 | |
| Row nickname and status line, section labels, quick action labels | SF Pro | 15 regular; labels semibold | subheadline | 49 | "Goes by Max" on its own line (proposed, Round 2; today "(Max)" after the name). |
| Ledger method; ledger note | SF Pro | 17 semibold; 15 regular, secondary | body; subheadline | 53; 49 | "Text, morning". |
| "days" label | SF Pro | 12 regular, secondary | caption | 43 | |
| Button labels | SF Pro | 17 semibold | headline | 53 | |
| Stamp initials | SF Pro Compressed | bold, 0.42 x stamp width (proposed, Round 2; the prototype's 0.36 read small at row size) | follows the stamp, which scales with `@ScaledMetric(relativeTo: .body)` | | Decorative: the stamp is hidden from VoiceOver. |
| Postmark method; date | SF Pro Condensed bold; SF Pro Compressed heavy | 0.15 and 0.19 x ring size, uppercase; date `monospacedDigit()` | follows the stamp | | Decorative; the status body says the same in words. |
| Widget name; due words | New York; SF Pro | headline; footnote | | | Proposed, Round 2. |

- APIs, checked against the iOS 27.2 simulator SDK's SwiftUI and SwiftUICore interfaces: `Font.system(_:design:weight:)` with `.serif`; `Font.width(_:)` and `fontWidth(_:)` with `.condensed` and `.compressed`; `Font.system(size:weight:design:)` for the stamp and postmark lettering, sized from the stamp; `monospacedDigit()`; `@ScaledMetric(relativeTo:)`.
- **Tabular figures** (CoreText on the macOS 26 system faces, the same families iOS ships): SF Pro, New York and SF Pro Condensed list "Monospaced Numbers" under Number Spacing, and with it all ten digits take one width (SF Pro 60.4, New York 52.5 at 100 pt). Default digits are proportional (SF Pro "1" is 44.3, "0" is 60.6), so every column of numbers takes `monospacedDigit()`: the days column, ledger dates, the postmark date. SF Pro Compressed Heavy's tabular digits vary by 0.2 at 100 pt, which doesn't show.
- **Bold Text:** system faces follow it through `legibilityWeight` with no extra code. Check every state with `.environment(\.legibilityWeight, .bold)` in a preview; the stamp and postmark lettering, set with `Font.system(size:)`, is the part to look at.
- Hierarchy from size, weight and space. Sentence case. No tracked caps, except the postmark ring, which is lettering on an object, not a label.
- Day words beat dates: "today", "tomorrow", "in 3 days". Dates read "Jan 13", with the year only when it isn't this year.
- Worst-case names for every check: "Maximiliana Longname-Fixture" (nickname "Max") and "Hank M. Zakroff" from the fixtures (P3).

## Color

Neutrals carry the page, ink is the one accent, brick is the only status color. Values are named once in `UI/DesignSystem.swift` (`DS.Colors`, through its `adaptive(light:dark:)` helper), and `AccentColor` in both asset catalogs becomes ink. Views never use `colorScheme` conditionals. The widget target can't see `UI/`, so the tokens it needs (paper, ink, pastDue, secondaryText and the two stamp colors) go in a file under `Shared/` that both targets compile (proposed, Round 2).

| Token | Light | Dark | Job | Contrast (light / dark) |
|---|---|---|---|---|
| `ink` (`AccentColor`) | `#1F3B63` | `#93B4E3` | Everything tappable: tint, quick action labels, the Log button fill, links, toggles. Also the postmark, the app name on onboarding and the P.S. mark. Nothing else. | 10.8 / 9.0 on paper; 11.3 / 8.0 on sheets |
| `pastDue` (brick) | `#A8321F` | `#FF8C73` | Past-due lines only: a "Your turn" row's status line, the detail headline "Your turn.", past-due words in widgets. Never on a count, a section label or a symbol on its own. | 6.4 / 8.4 on paper; 6.7 / 7.5 on sheets |
| `paper` | `#FAFAFB` | `#0E1014` | The page on Home, Contacts, person detail and onboarding; the widget background. Sheets, Settings and the paywall keep system backgrounds. | the ground |
| `text` | system `label` | system `label` | Names, headlines, values | 20.1 / 19.0 on paper |
| `secondaryText` | `#5C6170` | `#A0A7B4` | Status lines that aren't past due, nicknames, section labels, the "days" label, ledger dates, the subline, descriptions. Replaces `.secondary` on paper. | 5.9 / 7.9 on paper; 6.2 / 7.0 on sheets |
| `onInk` | `#FFFFFF` | `#0E1014` | Labels on an ink fill: Log a connection, Get started | 11.3 / 9.0 on ink |
| `stampPaper` | `#FBFAF7` | `#2A303B` | The stamp's body | 1.0 / 1.4 against paper. Decorative; the edge separates it. |
| `stampEdge` | `#A9AFBB` | `#566072` | The perforated edge stroke, plus a hairline shadow (black 8%, radius 1, y 0.5) | 2.1 / 3.0 against paper. Decorative: stamps are hidden from VoiceOver and the name carries the person. |
| Stamp field and initials | `Person.avatarColor` pairs from `AvatarColors` (#405) | same | Telling people apart at a glance | initials on the field 5.4-9.6 / 5.2-9.1 |
| Hairlines | system `separator` | system `separator` | Between register rows and ledger lines | decorative |

- **Never use system `.secondary` text on paper.** It is 3.4:1 on `#FAFAFB` in light mode and fails AA (6.2:1 in dark). That is why `secondaryText` exists.
- Increased Contrast (proposed, Round 2): `secondaryText` steps to `#414957` / `#C3CAD5` (8.7 / 11.5 on paper). The `adaptive` helper reads only light and dark today, so it needs the `accessibilityContrast` trait too.
- Ink and brick never sit on the same word; brick on ink is 1.7:1.
- The postmark's ink over stamp paper: 10.8 / 6.2.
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

## Layout

iPhone only (`TARGETED_DEVICE_FAMILY = 1`), one column.

| Where | Rule |
|---|---|
| Page margin | 24 pt on Home, Contacts, person detail and onboarding. Every block aligns to it. |
| Home, top | Toolbar: Select leading, Filter trailing, no large navigation title. Then the headline and subline as the first list row, 16 pt above the first section. |
| Register (Home, Contacts tab) | `List` with `.listStyle(.plain)` on paper (`scrollContentBackground(.hidden)`). No cards, no row backgrounds. A row is the stamp (top-aligned), the name block (name, "Goes by" line, status line), then the days column on the trailing edge, on the name's first baseline (number over "days"). Stamp to text 14 pt, name block to days column at least 8 pt, row padding 8 pt, row height at least 44 pt. Hairlines start at the name's leading edge (`alignmentGuide(.listRowSeparatorLeading)`). Section labels: SF Pro subheadline semibold in `secondaryText`. |
| Register at accessibility sizes | From `isAccessibilitySize` the row stacks: stamp, name block, then "9 days since last touch" as a line. Names wrap. |
| Row actions | Unchanged (I5): the leading full swipe "Log", the context menu with Log and Open, the VoiceOver action "Log connection", one combined VoiceOver label per row. |
| Person detail | Title block leading: the name, then "Friend. Bi-Weekly.", then the birthday line. The cancelled stamp trailing, top-aligned; at accessibility sizes it sits above the title. Then the status (headline and body), the quick actions as ink labels in a row 28 pt apart (stacked at accessibility sizes), "For next time" between hairlines, then the ledger. Blocks 28 pt apart. |
| Ledger (history) | Heading "Correspondence" (proposed, Round 2; today "History"). One line per touch: the date in a 64 pt column, then the method (and time of day) and the note. At accessibility sizes the date sits above the entry. A year heading when the year changes (proposed, Round 2), so the column never needs a year. Hairlines between lines. Edit and Delete as today (I3). |
| Log button | A full-width ink capsule, `controlSize(.large)`, in `safeAreaBar(edge: .bottom)` so scrolled content gets the system scroll-edge effect behind it (proposed, Round 2; the prototype's `safeAreaInset` left no backdrop at AX5). No Dynamic Type cap; the label may wrap to two lines (proposed, Round 2; the prototype capped it at AX2). Needs iOS 26 (R1.1). |
| Onboarding | A leading column, at most 420 pt wide (`OnboardingStepLayout.columnWidth`), 24 pt margins. The cancelled stamp as the hero, the app name in ink, the title, the description (two lines at most), the register sample (decorative, hidden from VoiceOver), and Get started pinned at the bottom. |
| Sheets, Settings, paywall | System grouped lists and sheets, with the ink tint. |
| Widgets | Paper background through `containerBackground(_:for:)`. Small up to 2 rows, medium up to 3. A row is a 28 pt stamp, the name on one line, and the due words. |
| Spacing | `DS.Spacing`: 2, 4, 8, 12, 14, 16, 24, 32, plus 28 between detail blocks (a new token, proposed, Round 2). |
| Corners | Concentric: an inner radius is the outer radius minus the padding between them. Buttons are capsules. Inside sheets and glass, inner shapes use `ConcentricRectangle` so they follow the container (iOS 26). The stamp has perforations, not a radius; its field has 0.04 x stamp width. Nothing else is rounded. |
| Touch targets | At least 44 pt: quick action labels (frame plus `contentShape`), the birthday line, Resume, Link to Contact, Remove, chips. |
| Resized windows | iOS 27 resizable windows and iPhone Duo: open, settled under epic #377 (`tasks/research/ios27-duo/`). |

### Stamp sizes

Height is 1.2 x width everywhere.

| Context | Width at Large | Scaling | Cap | Source |
|---|---|---|---|---|
| Home and Contacts rows | 36 | `@ScaledMetric(relativeTo: .body)` | 52 | prototype |
| Person detail, cancelled | 64 | `@ScaledMetric(relativeTo: .title)` | 96 | prototype at a fixed 64; scaling proposed, Round 2 |
| Onboarding hero, cancelled | 72 | fixed, decorative | | prototype |
| Onboarding register sample | 30 | fixed, decorative | | prototype |
| Widgets | 28 | fixed | | proposed, Round 2 |
| Select-mode chips, recent groups, bulk log sheet | 24 | fixed | | proposed, Round 2: H2 names four surfaces; these are the rest of today's round avatars |

## Iconography

- SF Symbols, outline, regular weight matched to the label's text style, monochrome. Names used on two or more screens live in `UI/Symbols.swift`. Ink only when tappable; `secondaryText` when informational. Retire the `.fill` glyphs: `DS.touchMethodIcon`, `exclamationmark.triangle.fill` on detail, `birthday.cake.fill` in the Birthday widget, `checkmark.circle.fill` in Fresh start.
- In use: `gift` (birthday), `birthday.cake` (birthday settings and widget), `moon.zzz` (snoozed), `pause.circle` (paused), `message`, `phone`, `video`, `envelope` (quick actions), `person.2` (people), `line.3.horizontal.decrease` (filter), `checkmark.circle` (Log swipe), `exclamationmark.triangle` (contact unavailable). The ledger uses method words, not glyphs.

**The stamp** (from `DLStamp`, `DLPerforated` and `HYStamp`): a `PerforatedEdge` shape with semicircle notches at a pitch of 0.2 x width and a radius of 0.065 x width, filled with `stampPaper` and stroked with `stampEdge` (max(0.75, 0.022 x width) pt). Inside, a field inset 0.12 x width: the contact photo when there is one (aspect fill, clipped to the field), otherwise the person's avatar color with initials. Hidden from VoiceOver.

**The postmark** (from `DLPostmarkView` and `DLCancelLines`): a double ring in ink (outer stroke 0.035 x size, inner 0.018 x size, inset 0.09 x size), the method above a short rule and the date below, rotated -9 degrees, with three wavy cancellation lines. It appears only on person detail (H3), cancelling the stamp: ring size 0.85 x stamp width, the stamp shifted 0.5 x stamp width to the trailing side, the ring's top at 0.62 x stamp width, so the ring sits over the stamp's lower leading edge and the lines run across the stamp and off its trailing edge. Content: the latest touch's method and date, "TEXT" over "NOV 21". A touch from an earlier year shows "NOV 2025" (proposed, Round 2). Nothing logged: no postmark. Hidden from VoiceOver; the status body carries the same facts.

Production names drop the `DL` prefix (`StampView`, `PerforatedEdge`, `PostmarkView`, `CancellationLines`) and live under `Shared/` so the widget can draw stamps (proposed, Round 2).

**App icon (H5):** an envelope whose flap reads as a tick, cream `#F4F1EA` on ink `#1F3B63` (10.0:1). Geometry, from the fixed `EnvelopeTick` in `DLIcons.swift` on `design-lab`, as shares of the canvas: the envelope is a rectangle from 17.6% to 82.4% across and 35.3% to 78.8% down; the tick's short arm starts exactly at the envelope's top-left corner; its vertex sits 40% across and 72% down the envelope; its long arm passes exactly through the top-right corner and runs on past it by 22% of the vertex-to-corner length. Stroke 5.9% of the canvas, round caps and joins. Built as an Icon Composer `.icon` (proposed path `StayInTouch/StayInTouch/AppIcon.icon`, replacing `Assets.xcassets/AppIcon.appiconset`): an ink background and the mark as flat cream layers, the envelope and the tick (proposed, Round 2), no baked gradients or shadows. Dark: cream on `#0E1014` (16.9:1, proposed, Round 2). Tinted and clear are the system's; the mark is one color, so it survives them. Validate with the `compose-app-icon` skill; Brad judges the glass on a device (issue #389). Reference render: `docs/screens/2026-12-15-design-audit/hybrid/icon-letterbook-tick.png`.

## Motion

See `design/motion.md`. The one signature moment (H4): after a touch is logged from person detail, the postmark lands on the stamp with a bounce-0 spring of about 0.3 s and an impact haptic. With Reduce Motion on, the new postmark cross-fades in; the haptic stays.

## References

See `design/references/`. Each screen is listed with what to take and what to ignore. None are captured yet.

## Verify before done

- A `#Preview` for each state above (Home, detail, onboarding, widgets), fed with worst-case real strings: the long-name fixture with its nickname, a three-digit days column, a touch from last year, a person never logged, unavailable, paused, snoozed, birthday today.
- Each state rendered with `RenderPreview` in light, dark, AX3, AX5 and Increased Contrast, and with Bold Text set through `.environment(\.legibilityWeight, .bold)`. Home and detail also on iPhone 17e (390 pt) and iPhone 18 Pro Max (440 pt).
- Onboarding descriptions: two lines at the default size on iPhone 18 Pro, read from the render.
- The contrast snippet rerun for any new or changed token.
- Each changed flow recorded under motion.md rule 12; the signature moment also with Reduce Motion on.
- Widgets on tinted and clear home screens.
- iOS 26 APIs (`safeAreaBar`, `ConcentricRectangle`, glass) land only after the iOS 26 target (R1.1). Until then they wait; they don't get `#available` fallbacks.
- Before touching a screen, re-read its [UI-ADJACENT] invariants (I2, I4, I5, I7, I17, I22, I27, I42, I49, I53, I57). Full unit suite green.

## Voice

Plain, short and true. Sentence case everywhere, buttons included ("Log a connection", "Get started", "Add from Contacts"). No exclamation marks, no emoji, no em dashes, no "oops". No `A · B · C` meta strings: the ledger reads "Text, morning", not "Text · Morning". Digits, not spelled-out numbers.

| Meaning | Words | Not |
|---|---|---|
| Overdue bucket, due today included (I23) | Section "Your turn"; row "Your turn, 3 days past due" or "Your turn, due today"; detail "Your turn." | "Overdue" in app copy. Siri phrases and intent titles keep "overdue" (I58). |
| Due soon | "Coming up"; "Due tomorrow"; "Due in 3 days" | "This week" |
| On track | "Later"; "Due in 12 days"; detail "Next due Jan 13." | "All good" (#395) |
| Last touch | "Last in touch 3 weeks ago, by text" (proposed, Round 2) | "Last talked" |
| Days column | "9" over "days"; "–" when nothing is logged | a number from the cadence anchor (I27) |
| Logging | Button "Log a connection" (proposed, Round 2; today "Log Connection"; matches the Siri phrase) | renaming the notification action "Log Connection" (I59) |
| Paused, snoozed | "Paused"; "Tracking paused."; "Snoozed"; "Snoozed until Jan 13." | |
| Birthdays | "Birthday Jan 13"; "Birthday today"; "Anna's birthday is today." | |
| Notes for next time | Heading "For next time", the note after a "P.S." mark (proposed, Round 2; today "Notes for next time") | |

**Onboarding copy (H6).** Each description fits in two lines at the default text size on a 6.3-inch iPhone (iPhone 18 Pro, 402 pt wide, so a 354 pt column inside the margins). That is about 90 characters of plain English. Line counts below were measured with CoreText (SF Pro 17 pt, iOS body tracking); the render decides.

| Screen | Today (lines) | Proposed, Round 2 (lines) |
|---|---|---|
| Welcome | "Remember to reach out to the people who matter." (2) | "Tells you when it's your turn with the people who matter. All of it stays on this phone." (2; the phase A prototype) |
| Contacts permission | "Keep In Touch reads names, nicknames, companies, birthdays and photos from your contacts, and looks up phone numbers and emails when you reach out. Your contacts are never sent to us." (5) | "Names, birthdays and photos come from Contacts. Your contacts never leave this phone." (2) |
| Notifications | "Keep In Touch reminds you when someone is due for a hello. You can change this anytime in Settings." (3) | "A nudge when it's your turn to reach out. Change it anytime in Settings." (2) |
| Contacts required, can ask | "Your list is built from the people in Contacts. Allow access, or try the app with sample data first." (3) | "Your list starts from Contacts. Allow access, or try it with sample data first." (2) |
| Contacts required, after a denial | "Your list is built from the people in Contacts. Turn on access in Settings, or try the app with sample data first." (3) | "Your list starts from Contacts. Turn on access in Settings, or try sample data first." (2) |
| Contact picker, some shared | "You chose to share only some contacts. Add the people you want to keep in touch with." (2) | "You shared only some contacts. Add the people you want to keep up with." (2) |
| Contact picker, none in Contacts | "There is no one in Contacts yet. You can add people later." (2) | keep |

- The UI launch test passes on the "Keep In Touch" title or the "Get Started" button (I60). Home loses its navigation title and onboarding's button becomes "Get started", so `StayInTouchUITests.swift` changes in the same PR.
- Notification wording is open (invariants, "Things that look like invariants but are open") and follows these rules. Today's templates break them ("It's %@'s birthday today!", "Birthday Today 🎂", em dashes); Round 2's notification group rewrites them. Hide-names (I41) and every identifier (I59) stay.

## Open questions for Round 2

1. **Postmark after a fresh start.** Fresh start sets `lastTouchAt` to now without writing an event (I19), so `lastTouchMethod` belongs to an older touch. Take the postmark from the newest `TouchEvent` (true to the ledger, but its date disagrees with the days column), or from the headline fields (agrees with the days column, but prints a method on a day nothing happened)?
2. **Group names on register rows.** Today's rows list groups after "Last talked"; the register row has no place for them, and Home search matches group names (I18), so a search by group shows rows with no visible reason. A secondary line always, or only while searching?
3. **Stamp field palette.** The eight avatar colors are saturated (`#FF6B6B`, `#FFD93D`) beside one ink accent. Keep them for telling people apart, or mute them toward paper?
4. **The Contacts disclosure.** The two-line permission copy drops "looks up phone numbers and emails when you reach out". Where does that sentence live: a footnote on the step, or only the system prompt's usage string?
5. **Due today in brick.** H1 says past-due lines; this spec also colors "due today" because I23 puts it in the overdue bucket and it needs attention today. Confirm.
6. **Stamps beyond H2's four surfaces** (select-mode chips, recent groups, bulk log sheet) and **widget type**: proposed here, not yet decided.
