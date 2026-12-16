# References

Screens from shipped apps that Keep In Touch borrows from. Claude reads these before UI work, the same way it reads `design/DESIGN.md`. Brad captures and curates them; Claude never downloads screenshots.

## Format

One PNG per screen, named `app-screen.png` (for example `mail-inbox.png`). Each gets an entry like this:

```
### mail-inbox.png
Take: one line per message, the date on the trailing edge, hairlines instead of cards.
Ignore: the blue unread dots and the category tabs.
```

- One line for what to take and one for what to ignore. The ignore line keeps another app's identity out of this one.
- Take structure, not values: a state template, a hierarchy, which number is the hero. Colors, typefaces and sizes come from `DESIGN.md` (ink, brick, paper; New York and SF Pro).
- 10-20 screens at most. Past 20, drop one before adding one.

## To capture

Candidates for Brad, most useful first. Where to look: Apple Design Award winners and finalists, Apple's Behind the Design stories, Apple's own apps for platform conventions, and one or two category norms to see what this app refuses.

| # | App | Screen | Why it's here |
|---|---|---|---|
| 1 | Mail (Apple, iOS 26) | Inbox | The closest shipped register: one line per correspondent, the date on the trailing edge, hairlines, no cards. Take the row rhythm for Home and the trailing column for the days count. |
| 2 | News (Apple) | Today, top of the feed | A New York headline over SF Pro body on a working screen, with a quiet date line. The model for Home's headline and subline. |
| 3 | Contacts (Apple, iOS 26) | A contact card | Platform convention for person detail: quick actions in Message, Call, FaceTime, Mail order, and how they size for touch. Ignore the contact poster. |
| 4 | Reminders (Apple) | Today or Scheduled with something past due | How the platform marks past due: color on the date words only, the rest of the row plain. The check for brick's job. |
| 5 | Flighty | A flight's status, and the empty state | One headline per state, stated in words before any color. The model for the states table. Ignore the departure-board yellow. |
| 6 | Things 3 | Today, and its empty state | Restraint: calm sections, one accent, an empty state that says little. Ignore the checkbox blue. |
| 7 | Day One | Timeline | A ledger with the date as its own column. The model for the history ledger's date column. |
| 8 | Slowly | A letter list and the stamp collection | Stamps as objects beside correspondence: perforation, scale next to a row. Ignore the illustrated stamp art and the delayed-delivery mechanic. |
| 9 | Dex or Clay | Home | The personal-CRM category norm: avatar grids, stat cards, streaks. Captured to name what Keep In Touch refuses, not to borrow. |

## Captured

None yet.
