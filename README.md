# Lock in bb

A private iPhone app for staying organised: check in each morning with your to-dos for the day, week, month and year. Native SwiftUI, dark and bold. No accounts, no network and no third-party code (the bundled Barlow fonts are under the SIL Open Font License, in `App/Resources/Fonts`).

## What it does

- **Day / Week / Month / Year** toggle, with arrows to look back or plan ahead.
- **Goals and steps:** a year goal can have month steps, a month goal week steps, and a week goal day steps. Open a goal to see how many of its steps are done, at that level and all the way down.
- **Streak:** days in a row with at least one thing ticked off, with this week's days lit up on the Today screen. It isn't broken until the day ends.
- **The one thing:** the Today screen puts one task front and centre. It's the first one still to do, or the one you pick (press and hold a task, or tap Change).
- **Pace:** the week, month and year screens show how many goals are done against where you should be by today.
- **Your why:** goals can carry the reason they matter, shown big on the goal's screen with a countdown and progress.
- **DONE.:** ticking something off shows a full-screen DONE with the day so far, the streak, the goal it moved forward and what's next. You can add a note there or later.
- **Left over:** unfinished tasks from earlier days show up so you can move them to today.
- **Add, rename, link and delete** tasks. Deleting a goal asks whether to delete its steps too.
- **Backup:** save every task to one file in Files, and restore it on any iPhone.
- **Import a plan:** add the goals and tasks from a plan file (the same format as a backup) to the ones you already have, with their dates, lengths, whys and links. Nothing is replaced.

## Layout

| Path | What |
|---|---|
| `Packages/LockInCore` | Pure Swift: dates, periods, tasks and their links, progress, validation, saving format. Unit and integration tested. |
| `App/Sources` | SwiftUI screens and on-device storage. |
| `project.yml` | XcodeGen project definition (the Xcode project is generated, never committed). |
| `.github/workflows/ci.yml` | Privacy check, core tests and an app build, on every push and pull request. |
| `.github/workflows/testflight.yml` | Signs the app and uploads it to TestFlight on every push to `main`. |

## Data

Tasks are saved in one JSON file in the app's private folder on the iPhone. It's protected until you first unlock the phone after a restart, and it's included in your iPhone's own iCloud or computer backup. Nothing is sent anywhere. This repository contains no personal data, and `.gitignore` blocks backup files.

## Build

CI builds on GitHub's macOS runners, so you don't need a Mac. To build locally with Xcode 15 or newer:

```sh
brew install xcodegen && xcodegen generate && open LockInBB.xcodeproj
cd Packages/LockInCore && swift test
```

## Installing

See [`docs/install.md`](docs/install.md).
