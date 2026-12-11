# Mileage

An iPhone app that records your drives automatically, lets you mark each one Personal or Business, and
reports reimbursable miles for any date range, exported to CSV or Google Sheets.

Native SwiftUI, iOS 17+, trips stored on the phone (SwiftData). No backend yet.

## What's in v1

- **Ledger**: money first. Amount owed to you, YTD miles and deduction, a daily timeline, and a red banner
  when tracking has stopped (for example, location set to "While Using"). Days you usually drive but have
  no drives recorded show "No drives recorded. Expected?".
- **Review**: unclassified drives, one card each. Personal or a business purpose
  (Property Visit, Client Visit, Other Business; add your own in Settings). The purpose is pre-guessed from
  your past drives to the same place.
- **Reports**: filter by date (This week / This month / Last month / All time or any From and To dates),
  see start and finish, miles and reimbursement per trip with totals, then **Export**:
  - **CSV** via the share sheet (Files, AirDrop, email, Drive app, ...).
  - **Google Sheets**: creates a new spreadsheet in your Drive.
- **Settings**: rate per mile (default 76 cents), purposes, Home location, tracking status, Google sign-in.

## Run it

You need a Mac with Xcode 15+ (16 recommended).

```sh
brew install xcodegen
xcodegen generate
open MileageTracker.xcodeproj
```

1. In Xcode, select the **MileageTracker** target, then Signing & Capabilities, and pick your Team.
   Change the bundle id (`com.coastridge.mileage`) in `project.yml` if you want a different one.
2. Run on your **iPhone** (Product, Run). Automatic drive detection only works on a real phone.
3. When asked for location, choose **While Using**, then **Change to Always Allow** when iOS offers it.
4. To try the screens without driving: Settings, Developer, **Load sample data** (debug builds only).

`MileageTracker.xcodeproj` is generated from `project.yml` and not committed. Re-run `xcodegen generate`
after adding or removing files.

## Google Sheets setup (one time)

Send to Google Sheets needs your own Google OAuth client, because the app talks to Google directly.

1. Go to the Google Cloud Console and create a project (or pick one).
2. Enable the **Google Sheets API**.
3. APIs & Services, OAuth consent screen: set it up (External is fine), add yourself as a test user.
4. Credentials, Create credentials, OAuth client ID, type **iOS**, and enter the bundle id from step 1 above.
5. Copy the client ID (it looks like `1234567890-abc.apps.googleusercontent.com`) into
   `GOOGLE_CLIENT_ID` in `project.yml`, run `xcodegen generate`, and rebuild.

The app only requests the `drive.file` scope: it can see spreadsheets it created, nothing else in your Drive.
Until a client ID is set, the Google Sheets button is disabled and CSV export still works.

## How drive detection works

`TripEngine` (pure logic, unit tested) receives location samples from `TripTracker`:

- A drive **starts** when speed passes about 10 mph. The start point is the last place you were stationary.
- A drive **ends** after about 4 minutes nearly still, or if no updates arrive for 10 minutes.
  Drives under 0.3 mile are discarded.
- iOS can pause or suspend the app while you are parked, so endings are also detected on the next location
  update and whenever the app comes to the foreground.
- Start and finish are reverse geocoded to addresses; set Home in Settings so they read "Home".

Known limits for v1: no manual start/stop button, the route line isn't stored, battery use hasn't been
profiled, and the light theme is forced. Tracking quality needs a few real-world weeks of testing.

## Tests and CI

`Tests/MileageTrackerTests` covers the reimbursement math (the design's 84.7 mi and $64.37 example), date
ranges, CSV output, gap days, purpose guessing and the trip engine. GitHub Actions
(`.github/workflows/ci.yml`) generates the project and runs them on a macOS runner for every push.

## Later

- AWS (or similar) for cloud backup and multiple devices
- PDF export, a Purpose filter on Reports
- Apple Watch or CarPlay-triggered start/stop
