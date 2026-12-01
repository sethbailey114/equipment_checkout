# Equipment Checkout Management System

A Flutter app for a university department administrator to manage equipment,
register borrowers, record checkouts, process returns, and review checkout
history. All data is stored locally in SQLite using the `sqflite` package and
persists after the app is closed and reopened.

## Features

- **Equipment:** add, edit, delete, search by name, and filter by category and
  availability. Availability is calculated from checkout records.
- **Borrowers:** register, edit, delete, and search borrowers, with a detail
  screen showing contact info, current checkouts, and past checkouts.
- **Checkouts:** assign available equipment to a borrower with a checkout date
  and due date, and mark equipment as returned.
- **History (bonus):** all checkouts with All, Active, Returned, and Overdue
  filters. Overdue is determined automatically from the stored due date.
- **Analytics (new):** a dashboard with summary statistics, an equipment
  category chart, and a monthly checkout activity chart with a 3, 6, or 12
  month selector. Every number is calculated from the SQLite database and
  updates automatically when equipment is added, checked out, or returned.

## Analytics dashboard

The Analytics tab is built with the `fl_chart` package. All figures come from
SQL queries on the local database, not hardcoded values.

- **Summary statistics:** total equipment, available equipment, active
  checkouts, and overdue checkouts. An item is overdue when its checkout is
  still active and its due date is earlier than today.
- **Equipment by category:** a pie chart with a legend and percentages. Tap a
  slice to enlarge it.
- **Checkout activity:** a bar chart of checkouts per calendar month. Each
  month shows Active (orange) and Returned (teal) bars, grouped by the month
  the checkout was made.
- **Reporting period:** a selector switches the chart between the last 3, 6,
  and 12 calendar months.
- **Live updates:** the dashboard reloads whenever the database changes.
- **Empty data:** a message is shown instead of a chart when there is no
  equipment or no checkouts in the selected period.

### Screenshots

![Analytics overview](screenshots/analytics-overview.png)

![Checkout activity, last 3 months](screenshots/analytics-3-months.png)

![Checkout activity, last 6 months](screenshots/analytics-6-months.png)

![Checkout activity, last 12 months](screenshots/analytics-12-months.png)

## Business rules

- Equipment that is checked out cannot be checked out again.
- The due date must be later than the checkout date.
- Equipment and borrowers with checkout history cannot be deleted.
- Returning an item keeps the checkout in the history.
- Required fields and email format are validated, with clear error messages.

## Project structure

```
lib/
  main.dart
  database/    SQLite setup and all queries (db_helper.dart)
  models/      Equipment, Borrower, Checkout
  screens/     Equipment, Borrowers, Checkouts, History, Analytics, and form screens
  widgets/     Reusable status chip, empty state, and checkout card
  utils/       Date formatting, validation, and shared helpers
screenshots/   Analytics dashboard screenshots used in this README
```

## How to run

This app uses `sqflite`, so run it on an Android emulator or device
(it does not run in Chrome).

1. Install Flutter and start an Android emulator.
2. In the project folder, run:

   ```
   flutter pub get
   flutter devices
   flutter run -d <emulator-id>
   ```

   For example: `flutter run -d emulator-5554`

Sample equipment and borrowers are added the first time the app runs so the
workflow can be tested right away.