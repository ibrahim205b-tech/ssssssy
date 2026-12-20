# Database design · تصميم قاعدة البيانات

SQLite (single file `alhajji_expenses.db` in the app's databases directory), accessed through `sqflite`.
Foreign keys are enforced (`PRAGMA foreign_keys = ON`) on every connection. Schema version: **1**.

## Tables

| Table | Purpose | Key constraints |
|---|---|---|
| `users` | Staff accounts and PIN hashes | `role IN ('admin','employee')`, `is_active IN (0,1)`, `pin_hash` + `pin_salt` (PBKDF2-HMAC-SHA256, 10,000 iterations) |
| `expense_categories` | Expense categories (never deleted) | `name UNIQUE`, `is_active IN (0,1)`, `icon_key`, `sort_order` |
| `expenses` | Every expense, including custom ones | `transaction_id UNIQUE`, `request_id UNIQUE` (idempotency), `amount_iqd > 0`, `status IN ('active','cancelled')`, `business_date` length 10, FK to `expense_categories` and `users` |
| `daily_sales` | Sales entered per business day | `business_date UNIQUE`, `sales_iqd >= 0` |
| `daily_closings` | Locked days with snapshot totals | `business_date UNIQUE`, snapshot columns, FK to `users` |
| `audit_logs` | Append-only change history | `action`, `entity`, `entity_id`, `user_id`, `created_at`, `details` (JSON) |
| `app_settings` | Business settings (restaurant name, WhatsApp number) | `key PRIMARY KEY` |

## Indexes

- `idx_expenses_business_date` on `expenses(business_date)`: day and range reports.
- `idx_expenses_category` on `expenses(category_id)`: category breakdown and filters.
- `idx_expenses_status_date` on `expenses(status, business_date)`: active-only totals.
- `idx_audit_entity` on `audit_logs(entity, entity_id)`: per-record history.
- Unique indexes on `transaction_id`, `request_id`, `expense_categories.name`, `daily_sales.business_date`, `daily_closings.business_date`.

## Timestamps and time zone

- `created_at`, `updated_at`, `cancelled_at`, `locked_at` are **UTC epoch milliseconds**.
- `expenses.business_date` (`YYYY-MM-DD`) is derived from the **Baghdad wall clock (UTC+3, no DST)** at registration. It determines which trading day a late-night expense belongs to.
- Display converts UTC to Baghdad time. The original `created_at` is never changed by an edit.

## Transaction IDs

Format `HJ-YYYYMMDD-XXXX`, where the date is the Baghdad business date and `XXXX` is 4 characters from a 32-symbol alphabet that excludes 0/O/1/I. The unique index is authoritative; the repository retries up to three times on a collision.

## Idempotency

Each registration screen generates a `request_id` once. A repeated submission (double tap, retry) returns the already-saved expense. This is also enforced under concurrency by the unique index.

## Audit log

Each write adds a row in the same transaction as the change. Actions include `expense_registered`, `expense_updated` (with `changes: {field: {old, new}}`), `expense_cancelled` (with reason), `sales_created`, `sales_updated`, `day_locked`, `day_unlocked`, `category_created/renamed/enabled/disabled`, `user_created/enabled/disabled`, `pin_changed`. Rows are never updated or deleted by the app.

## Cancellation instead of deletion

Expenses are never deleted. `status` becomes `cancelled` with `cancelled_at` and `cancel_reason`. Totals exclude cancelled rows; history can show them when requested.

## Migrations

`AppDatabase.schemaVersion` is the version. `onCreate` builds version 1 and seeds the six default categories. Future changes go into `_onUpgrade(oldVersion, newVersion)`, in ordered `if (oldVersion < N)` blocks. Each migration must keep the `requiredTables` list in `database.dart` valid, because backup validation checks it.

## Integrity and backups

- `PRAGMA integrity_check` runs on every backup and restore.
- Backups use `VACUUM INTO`, which produces a consistent copy while the database is open.
- A restored file is validated (readable, integrity `ok`, all required tables present) before it replaces the live database. The previous database is first saved as `before_restore_<timestamp>.db`.

## Business rules enforced in the application layer

- Only administrators can edit, cancel, lock, unlock, or change categories and users.
- A locked day cannot be changed by an employee. Administrators can, and the change is audited.
- The last active administrator cannot be disabled.
- The estimated remaining balance is `sales − expenses` for the day. It is labelled as an estimate everywhere it appears, because it is not verified net profit.
