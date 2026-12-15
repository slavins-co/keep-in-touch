# Notification and Siri wording, as shipped (input for the critique)

Notifications are system UI and can't be previewed, so this lists the strings. Source: `StayInTouch/StayInTouch/Notifications/NotificationScheduler.swift` unless noted. Collected 2026-12-15 by the D5 preview lane.

| Surface | Line | Strings |
|---|---|---|
| Daily titles | :699-705 | "Time to reconnect" (due today), "Don't lose touch" (overdue), "Coming up soon" (due soon) |
| Combined title | :363 | "Your connections today" |
| Digest title | :410 | "Your week in touch" |
| Per-person titles | :383, :485 | the daily titles |
| Single body (random) | :17 | "Reach out to %@", "Time to catch up with %@", "Drop %@ a message today", "It's been a while — say hi to %@", "%@ would love to hear from you", "Don't forget about %@ — check in today" |
| Multi body (random) | :26 | "%d people need your attention, including %@", "Catch up with %d people today, including %@", "%d connections are waiting, including %@" |
| Hide-names single | :32 | "Time to reconnect with someone", "You have an overdue connection", "Check in with a contact today", "Someone could use a check-in", "A connection is waiting for you", "Don't let a friendship slip away" |
| Hide-names multi | :41 | "You have %d connections to catch up on", "%d people need your attention", "%d connections are waiting for you" |
| Birthday title | :618 | "Birthday Today 🎂", "Leap-Day Birthday 🎂" |
| Birthday body | :47 | "It's %@'s birthday today!", "Wish %@ a happy birthday!", "Don't forget — it's %@'s birthday!", "%@ is celebrating a birthday today!" |
| Birthday hidden | :54 | "A contact has a birthday today!", "Someone is celebrating a birthday!", "Time to send birthday wishes!" |
| Leap-day body | :62 | "Leap-day baby alert! No Feb 29 this year, so celebrate %@ today 🎂", "%@ is a leap-year legend — their birthday is skipping town this year, so wish them well today!", "Technically %@'s birthday doesn't exist this year. Don't tell them that — say happy birthday today 🎂", "Feb 29 took the year off, but %@ still deserves a birthday hello today!" |
| Leap-day hidden | :69 | "A leap-day birthday lands today (Feb 29 is skipping this year)!", "Someone's leap-year birthday is observed today — send a little love!" |
| Birthday grouped title | :649 | "Birthdays Today 🎂", "Leap-Day Birthdays 🎂" |
| Birthday grouped body | :669-684 | "A and B have birthdays today!", "A, B, and N other(s) have birthdays today!"; leap-day suffix "have leap-day birthdays — celebrate today!"; hidden "Multiple contacts have birthdays today!", "Multiple leap-day birthdays are observed today!" |
| Action button | :111 | "Log Connection" (identifier frozen, I59) |
| Siri dialog | `AppIntents/LogTouchIntent.swift:62` | "Logged \(method) with \(name)." |
| Intent errors | `AppIntents/IntentError.swift:13-19` | "That contact is no longer in Keep In Touch. Edit this shortcut to pick another."; "Couldn't save the connection. Please try again."; "Open Keep In Touch once, then try this shortcut again." |
