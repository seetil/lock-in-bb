# Lock in bb

A private iPhone app for staying organised: check in each morning with your to-dos for the day, week, month and year. Native SwiftUI. No accounts, no network and no third-party code.

## What it does

- **Day / Week / Month / Year** toggle, with arrows to look back or plan ahead.
- **Goals and steps:** a year goal can have month steps, a month goal week steps, and a week goal day steps. Open a goal to see how many of its steps are done, at that level and all the way down.
- **Morning check-in:** the Today screen shows how this week, month and year are going. Unfinished tasks from earlier days show up so you can move them to today.
- **Tick off with a comment:** when you complete a task you can add a note. You can edit it later.
- **Add, rename, link and delete** tasks. Deleting a goal asks whether to delete its steps too.
- **Backup:** save every task to one file in Files, and restore it on any iPhone.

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
