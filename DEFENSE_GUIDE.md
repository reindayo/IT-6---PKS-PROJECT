# PK's Resort — IT 6 Defense Guide

Owner line: **PK's Resort — Owned & Managed by the Bennun Family**

Use this guide for the 3-minute live defense. It explains the four tables in plain English, answers the Core Project Questions A–D directly, and gives a click-by-click demo script.

## Core Project Question A — What is the system and what problem does it solve?

PK's Resort replaces a paper schedule booklet with a small PostgreSQL-backed web app. The clerk can register a person, choose one of six rooms or the exclusive 5-hour event, record dates and a downpayment, and see totals and remaining balances without doing manual arithmetic. The database stores four things: persons (`customers`), places (`accommodations`), price rules (`rate_tiers`) and bookings (`schedules`). The browser is only a desk view; PostgreSQL is the source of truth.

## Core Project Question B — How do the tables relate for the ERD?

- `customers ||--o{ schedules`: one person can have many bookings; each booking has exactly one person.
- `accommodations ||--o{ rate_tiers`: one room or event can have many price tiers; each tier belongs to exactly one accommodation.
- `accommodations ||--o{ schedules`: one place can host many bookings; each booking names exactly one place.
- `rate_tiers ||--o{ schedules`: one price rule can be used by many bookings; each booking chooses exactly one tier.

The browser sees the UI word **Persons**, while the database table stays `customers` for schema stability.

## Core Project Question C — What rules protect the data?

Primary keys give every row a stable ID. Foreign keys require every booking to point to a real person, place and price rule. `ON DELETE RESTRICT` protects booking history; `ON DELETE CASCADE` only removes tiers when their parent accommodation is removed. `CHECK` constraints allow only the three statuses (`UNPAID`, `DOWNPAYMENT`, `PAID`), non-negative money, person counts from 1 to 7, and room/event type values.

The `validate_schedule_rules()` trigger adds the resort rules: rooms need checkout after check-in, events use the same day twice, downpayment cannot exceed the total, `PAID` must equal the full total, `DOWNPAYMENT` must be partial, and one accommodation cannot be booked twice for overlapping dates. The trigger returns SQLSTATE `23505` for overlaps, so the API answers `409`; ordinary bad input answers `400`; missing rows answer `404`.

## Core Project Question D — How does the app use PostgreSQL and demonstrate the required queries?

`server.js` is the only client of PostgreSQL. Every browser value is sent through `$1`, `$2`, ... placeholders, and credentials stay in `.env`. The `v_schedule_details` view performs the four-table join and derives `nights`, `total_amount`, `downpayment_amount`, `remaining_balance`, weekday labels and the time window. The API exposes `GET`, `POST`, `PATCH` and `DELETE` routes; the browser fetches those routes and refreshes the ledger after each change. `pks_resort_complete.sql` demonstrates `SELECT`, `INNER JOIN`, `LEFT JOIN`, `GROUP BY`, `COUNT`, `SUM`, `INSERT`, `UPDATE` and `DELETE`; its write examples end with `ROLLBACK`, so the demo is repeatable.

## Table dictionary for the ERD and slides

### 1. `customers` — persons

| Column | Key / constraint | Plain-English meaning |
| --- | --- | --- |
| `customer_id` | `SERIAL PRIMARY KEY` | Unique number for one person. |
| `full_name` | `NOT NULL`, 2–100 characters | Person's complete name. |
| `email` | `UNIQUE`, lowercase | Contact email used to detect duplicates. |
| `phone` | `NOT NULL`, 7–20 characters | Philippine mobile number. |
| `address` | nullable | Optional address. |
| `created_at` | default `CURRENT_TIMESTAMP` | When the person was added. |
| `updated_at` | trigger-managed | Last edit time. |

### 2. `accommodations` — rooms and the event

| Column | Key / constraint | Plain-English meaning |
| --- | --- | --- |
| `accommodation_id` | `SERIAL PRIMARY KEY` | Unique number for one room or event. |
| `name` | `UNIQUE` | Room 1–6 or `Exclusive Resort Event (5 Hours)`. |
| `accommodation_type` | `CHECK ROOM/EVENT` | Decides room rules versus event rules. |
| `capacity` | `CHECK 1–7` | Physical person limit. |
| `description` | `NOT NULL` | Holds the exact exclusive-event rule for EVENT rows. |
| `is_active` | default `TRUE` | Allows an old place to be retired. |
| `created_at` | default `CURRENT_TIMESTAMP` | When the place was added. |

### 3. `rate_tiers` — price rules

| Column | Key / constraint | Plain-English meaning |
| --- | --- | --- |
| `rate_tier_id` | `SERIAL PRIMARY KEY` | Unique number for one price rule. |
| `accommodation_id` | `FK -> accommodations`, `ON DELETE CASCADE` | Which room or event this price belongs to. |
| `tier_name` | unique with `accommodation_id` | `Up to 2 persons`, `Up to 7 persons`, or `Flat 5-hour event`. |
| `max_persons` | `CHECK 1–7` | Highest allowed person count. |
| `rate_amount` | `NUMERIC(10,2)`, `> 0` | ₱1,499, ₱3,499 or ₱9,000. |
| `rate_basis` | `CHECK PER_NIGHT/FLAT` | How the total is calculated. |
| `is_active` | default `TRUE` | Allows an old price to be retired. |
| `created_at` | default `CURRENT_TIMESTAMP` | When the price was added. |

### 4. `schedules` — bookings

| Column | Key / constraint | Plain-English meaning |
| --- | --- | --- |
| `schedule_id` | `SERIAL PRIMARY KEY` | Unique number for one booking. |
| `customer_id` | `FK -> customers`, `ON DELETE RESTRICT` | Person who booked. |
| `accommodation_id` | `FK -> accommodations`, `ON DELETE RESTRICT` | Place booked. |
| `rate_tier_id` | `FK -> rate_tiers`, `ON DELETE RESTRICT` | Price rule chosen. |
| `booking_kind` | `CHECK ROOM_STAY/EVENT_5HR` | Decides the date rule. |
| `check_in_date` | `DATE NOT NULL` | First day. |
| `check_out_date` | `DATE NOT NULL` | Later day for rooms; same day for events. |
| `person_count` | `CHECK 1–7` | Must fit the chosen tier. |
| `downpayment_amount` | `NUMERIC(10,2)`, `>= 0` | Amount already paid. |
| `payment_status` | `CHECK` of three statuses | `UNPAID`, `DOWNPAYMENT` or `PAID`. |
| `paid_at` | filled only for `PAID` | Proof the booking was settled. |
| `notes` | nullable | Clerk reminder. |
| `created_at` | default `CURRENT_TIMESTAMP` | When the booking was made. |
| `updated_at` | trigger-managed | Last edit time. |

`DOWNPAYMENT` means a partial amount has been paid with remaining balance due at check-in. The required example is Peter Parker: 1 night, ₱1,499 total, ₱1,000 downpayment, ₱499 remaining. The correct weekday example is Mon, 2026-11-02 → Thu, 2026-11-05.

## 3-minute live demo script

### 0:00–0:35 — Reset and prove the seed

Stop the running app before `pks_resort_complete.sql` drops the database. In PowerShell, from the project folder:

```powershell
$bin = "C:\Program Files\PostgreSQL\19\bin"
& "$bin\psql.exe" -U postgres -d postgres -v ON_ERROR_STOP=1 -f pks_resort_complete.sql
```

Point to the final count row: **7 accommodations, 13 rate tiers, 16 persons, 20 schedules**.

### 0:35–1:10 — Show the join and the money example

```powershell
& "$bin\psql.exe" -U postgres -d pks_resort -c "SELECT payment_status, COUNT(*) bookings, SUM(total_amount) total_php, SUM(downpayment_amount) paid_php, SUM(remaining_balance) balance_php FROM v_schedule_details GROUP BY payment_status ORDER BY payment_status;"
& "$bin\psql.exe" -U postgres -d pks_resort -c "SELECT full_name, nights, total_amount, downpayment_amount, remaining_balance, payment_status FROM v_schedule_details WHERE full_name = 'Peter Parker';"
```

Expected grouped rows: `DOWNPAYMENT 11 / ₱91,475 / ₱29,500 / ₱61,975`, `PAID 5 / ₱31,489 / ₱31,489 / ₱0`, `UNPAID 4 / ₱28,491 / ₱0 / ₱28,491`. Peter Parker shows `₱1,499 / ₱1,000 / ₱499`.

### 1:10–2:30 — Click through the web app

Start the app with `npm start` and open <http://localhost:3000>.

1. Point to the logo, ownership line, database pill, summary strip and the schedule booklet.
2. Click **+ Add person**, enter a fictional name, lowercase email and `+63 917 000 5555`, then **Save person**.
3. Click **+ New booking**, choose that person, choose a free room tier, set dates, persons and downpayment, then **Create booking**.
4. Click **Settle** on the new row: downpayment becomes the full total, remaining becomes ₱0 and the status becomes `PAID`.
5. Use the search box, status filter, person filter and date filters; click **Reset** and show that search is cleared too.
6. Click **Edit**, change the downpayment or status, then **Save changes**.
7. Click **Delete** and confirm; the row disappears.

### 2:30–3:00 — Close with integrity and API behavior

Say: "The trigger rejects overlapping dates, impossible payment states and over-limit person counts in the database, not just in the browser." Show one duplicate booking attempt returning `409 Conflict`, one invalid date returning `400 Bad Request`, and one missing schedule ID returning `404 Not Found`. End with: "The database is the source of truth; the webpage is a fast desk view for the Bennun Family's PK's Resort."
