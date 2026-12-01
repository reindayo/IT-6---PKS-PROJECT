-- ============================================================================
-- PK's Resort - COMPLETE SQL SUBMISSION
-- Run from psql while connected to the postgres database:
--   psql -U postgres -d postgres -f pks_resort_complete.sql
--
-- Part 1 creates a fresh database.
-- Part 2 creates the four tables, keys, foreign keys, constraints, indexes,
--         triggers and the reporting view.
-- Part 3 inserts fictional dummy data only.
-- Part 4 demonstrates SELECT, INNER JOIN, LEFT JOIN, GROUP BY, COUNT, SUM,
--         INSERT, UPDATE and DELETE. The write demo ends with ROLLBACK so the
--         file can be run again safely. Change ROLLBACK to COMMIT to keep it.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- PART 1 - CREATE DATABASE
-- ----------------------------------------------------------------------------

-- Remove an older demo database so this file always starts clean.
DROP DATABASE IF EXISTS pks_resort;

-- Create the database used by both the SQL demo and the Express app.
CREATE DATABASE pks_resort;

-- Switch the current psql session to the new database.
\connect pks_resort

-- ----------------------------------------------------------------------------
-- PART 2 - TABLES, PRIMARY KEYS, FOREIGN KEYS, CONSTRAINTS AND VIEW
-- ----------------------------------------------------------------------------

-- Drop the reporting view first because it reads all four tables.
DROP VIEW IF EXISTS v_schedule_details;

-- Drop child tables before parent tables so foreign keys do not block cleanup.
DROP TABLE IF EXISTS schedules CASCADE;
DROP TABLE IF EXISTS rate_tiers CASCADE;
DROP TABLE IF EXISTS customers CASCADE;
DROP TABLE IF EXISTS accommodations CASCADE;

-- Drop old function versions so the file can replace an earlier database.
DROP FUNCTION IF EXISTS validate_schedule_rules() CASCADE;
DROP FUNCTION IF EXISTS set_updated_at() CASCADE;

-- This table stores the six rooms and the one exclusive 5-hour event.
CREATE TABLE accommodations (
    accommodation_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    accommodation_type VARCHAR(20) NOT NULL,
    capacity INTEGER NOT NULL,
    description TEXT NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- No two accommodations may share the same name.
    CONSTRAINT uq_accommodation_name UNIQUE (name),
    -- Only ROOM and EVENT are valid accommodation types.
    CONSTRAINT chk_accommodation_type CHECK (accommodation_type IN ('ROOM', 'EVENT')),
    -- Capacity must be between 1 and 7 persons.
    CONSTRAINT chk_accommodation_capacity CHECK (capacity BETWEEN 1 AND 7)
);

-- This table stores the three price rules: ₱1,499, ₱3,499 and ₱9,000.
CREATE TABLE rate_tiers (
    rate_tier_id SERIAL PRIMARY KEY,
    accommodation_id INTEGER NOT NULL,
    tier_name VARCHAR(100) NOT NULL,
    max_persons INTEGER NOT NULL,
    rate_amount NUMERIC(10,2) NOT NULL,
    rate_basis VARCHAR(20) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- A tier disappears only if its parent accommodation is removed.
    CONSTRAINT fk_rate_tiers_accommodation
        FOREIGN KEY (accommodation_id) REFERENCES accommodations (accommodation_id) ON DELETE CASCADE,
    -- One accommodation cannot have two tiers with the same name.
    CONSTRAINT uq_rate_tier_per_accommodation UNIQUE (accommodation_id, tier_name),
    -- The person limit must be between 1 and 7.
    CONSTRAINT chk_rate_tier_max_persons CHECK (max_persons BETWEEN 1 AND 7),
    -- Prices must be greater than zero.
    CONSTRAINT chk_rate_amount_positive CHECK (rate_amount > 0),
    -- Only PER_NIGHT and FLAT pricing are valid.
    CONSTRAINT chk_rate_basis CHECK (rate_basis IN ('PER_NIGHT', 'FLAT'))
);

-- This table stores each person once; the UI calls these rows "Persons".
CREATE TABLE customers (
    customer_id SERIAL PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(180) NOT NULL,
    phone VARCHAR(20) NOT NULL,
    address VARCHAR(200),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- No two persons may share an email address.
    CONSTRAINT uq_customer_email UNIQUE (email),
    -- Names must contain between 2 and 100 characters.
    CONSTRAINT chk_customer_name CHECK (length(trim(full_name)) BETWEEN 2 AND 100),
    -- Emails are stored in lowercase for predictable lookup.
    CONSTRAINT chk_customer_email_lowercase CHECK (email = lower(email)),
    -- Phone text must be a sensible length.
    CONSTRAINT chk_customer_phone_length CHECK (length(trim(phone)) BETWEEN 7 AND 20)
);

-- This table stores one booking: one person, one place and one price rule.
CREATE TABLE schedules (
    schedule_id SERIAL PRIMARY KEY,
    customer_id INTEGER NOT NULL,
    accommodation_id INTEGER NOT NULL,
    rate_tier_id INTEGER NOT NULL,
    booking_kind VARCHAR(20) NOT NULL,
    check_in_date DATE NOT NULL,
    check_out_date DATE NOT NULL,
    person_count INTEGER NOT NULL,
    downpayment_amount NUMERIC(10,2) NOT NULL DEFAULT 0,
    payment_status VARCHAR(20) NOT NULL,
    paid_at TIMESTAMP,
    notes TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- A person with booking history cannot be deleted.
    CONSTRAINT fk_schedules_customer
        FOREIGN KEY (customer_id) REFERENCES customers (customer_id) ON DELETE RESTRICT,
    -- An accommodation with booking history cannot be deleted.
    CONSTRAINT fk_schedules_accommodation
        FOREIGN KEY (accommodation_id) REFERENCES accommodations (accommodation_id) ON DELETE RESTRICT,
    -- A price rule used by a booking cannot be deleted.
    CONSTRAINT fk_schedules_rate_tier
        FOREIGN KEY (rate_tier_id) REFERENCES rate_tiers (rate_tier_id) ON DELETE RESTRICT,
    -- Only ROOM_STAY and EVENT_5HR are valid booking kinds.
    CONSTRAINT chk_booking_kind CHECK (booking_kind IN ('ROOM_STAY', 'EVENT_5HR')),
    -- A booking must contain between 1 and 7 persons.
    CONSTRAINT chk_schedule_person_count CHECK (person_count BETWEEN 1 AND 7),
    -- Downpayment cannot be negative.
    CONSTRAINT chk_downpayment_nonnegative CHECK (downpayment_amount >= 0),
    -- Only the three required payment statuses are allowed.
    CONSTRAINT chk_payment_status CHECK (payment_status IN ('UNPAID', 'DOWNPAYMENT', 'PAID')),
    -- Status, downpayment and paid_at must agree with each other.
    CONSTRAINT chk_payment_consistency CHECK (
        (payment_status = 'UNPAID' AND downpayment_amount = 0 AND paid_at IS NULL) OR
        (payment_status = 'DOWNPAYMENT' AND downpayment_amount > 0 AND paid_at IS NULL) OR
        (payment_status = 'PAID' AND downpayment_amount > 0 AND paid_at IS NOT NULL)
    ),
    -- The same person cannot start the same booking twice in one place.
    CONSTRAINT uq_schedule_slot UNIQUE (customer_id, accommodation_id, check_in_date)
);

-- This index speeds up price-rule lookups by accommodation.
CREATE INDEX idx_rate_tiers_accommodation ON rate_tiers (accommodation_id);
-- This index speeds up person filtering.
CREATE INDEX idx_schedules_customer ON schedules (customer_id);
-- This index speeds up accommodation date checks.
CREATE INDEX idx_schedules_accommodation ON schedules (accommodation_id);
-- This index speeds up rate-tier lookups.
CREATE INDEX idx_schedules_rate_tier ON schedules (rate_tier_id);
-- This index speeds up check-in date filtering.
CREATE INDEX idx_schedules_check_in ON schedules (check_in_date);
-- This index speeds up payment-status filtering.
CREATE INDEX idx_schedules_payment ON schedules (payment_status);
-- This composite index speeds up status plus date filtering together.
CREATE INDEX idx_schedules_payment_dates ON schedules (payment_status, check_in_date);

-- This function refreshes updated_at before any customer or schedule UPDATE.
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Apply set_updated_at() to customers.
DROP TRIGGER IF EXISTS trg_customers_updated_at ON customers;
CREATE TRIGGER trg_customers_updated_at
    BEFORE UPDATE ON customers
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- Apply set_updated_at() to schedules.
DROP TRIGGER IF EXISTS trg_schedules_updated_at ON schedules;
CREATE TRIGGER trg_schedules_updated_at
    BEFORE UPDATE ON schedules
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- This function enforces resort rules with simple IF statements.
CREATE OR REPLACE FUNCTION validate_schedule_rules() RETURNS TRIGGER AS $$
DECLARE
    v_tier_accommodation_id INTEGER;
    v_accommodation_type VARCHAR(20);
    v_rate_basis VARCHAR(20);
    v_rate_amount NUMERIC(10,2);
    v_max_persons INTEGER;
    v_total NUMERIC(10,2);
BEGIN
    -- Read the active price rule and its parent accommodation.
    SELECT rt.accommodation_id, a.accommodation_type, rt.rate_basis,
           rt.rate_amount, rt.max_persons
      INTO v_tier_accommodation_id, v_accommodation_type, v_rate_basis,
           v_rate_amount, v_max_persons
      FROM rate_tiers rt
      JOIN accommodations a ON a.accommodation_id = rt.accommodation_id
     WHERE rt.rate_tier_id = NEW.rate_tier_id
       AND rt.is_active = TRUE
       AND a.is_active = TRUE;

    -- Missing or inactive price rules are rejected.
    IF NOT FOUND THEN
        RAISE EXCEPTION 'rate tier % is missing or inactive', NEW.rate_tier_id
            USING ERRCODE = '23503';
    END IF;

    -- The price rule must belong to the chosen accommodation.
    IF NEW.accommodation_id <> v_tier_accommodation_id THEN
        RAISE EXCEPTION 'the selected price rule does not belong to this accommodation'
            USING ERRCODE = '23514';
    END IF;

    -- Rooms need a later checkout day and a per-night rate.
    IF NEW.booking_kind = 'ROOM_STAY' THEN
        IF v_accommodation_type <> 'ROOM' OR v_rate_basis <> 'PER_NIGHT' THEN
            RAISE EXCEPTION 'room stays require an active ROOM per-night rate tier'
                USING ERRCODE = '23514';
        END IF;
        IF NEW.check_out_date <= NEW.check_in_date THEN
            RAISE EXCEPTION 'room check-out must be after check-in'
                USING ERRCODE = '23514';
        END IF;
        v_total := (NEW.check_out_date - NEW.check_in_date) * v_rate_amount;
    ELSE
        -- Events need the same day twice and a flat rate.
        IF v_accommodation_type <> 'EVENT' OR v_rate_basis <> 'FLAT' THEN
            RAISE EXCEPTION 'exclusive events require an active EVENT flat rate tier'
                USING ERRCODE = '23514';
        END IF;
        IF NEW.check_out_date <> NEW.check_in_date THEN
            RAISE EXCEPTION 'exclusive events use the same check-in and check-out date'
                USING ERRCODE = '23514';
        END IF;
        v_total := v_rate_amount;
    END IF;

    -- Overlapping bookings are rejected as a conflict (SQLSTATE 23505).
    IF EXISTS (
        SELECT 1
          FROM schedules s
         WHERE s.accommodation_id = NEW.accommodation_id
           AND s.schedule_id IS DISTINCT FROM NEW.schedule_id
           AND daterange(s.check_in_date,
                         CASE WHEN s.booking_kind = 'EVENT_5HR'
                              THEN s.check_in_date + 1
                              ELSE s.check_out_date END, '[)')
               && daterange(NEW.check_in_date,
                            CASE WHEN NEW.booking_kind = 'EVENT_5HR'
                                 THEN NEW.check_in_date + 1
                                 ELSE NEW.check_out_date END, '[)')
    ) THEN
        RAISE EXCEPTION 'this accommodation is already booked on those dates'
            USING ERRCODE = '23505';
    END IF;

    -- Person count must fit the chosen tier.
    IF NEW.person_count > v_max_persons THEN
        RAISE EXCEPTION 'person_count cannot exceed tier limit %', v_max_persons
            USING ERRCODE = '23514';
    END IF;

    -- Downpayment cannot exceed the derived total.
    IF NEW.downpayment_amount > v_total THEN
        RAISE EXCEPTION 'downpayment_amount cannot exceed total amount %', v_total
            USING ERRCODE = '23514';
    END IF;

    -- PAID requires the exact total.
    IF NEW.payment_status = 'PAID' AND NEW.downpayment_amount <> v_total THEN
        RAISE EXCEPTION 'PAID requires downpayment_amount to equal total amount %', v_total
            USING ERRCODE = '23514';
    END IF;

    -- DOWNPAYMENT must be partial: more than zero but less than the total.
    IF NEW.payment_status = 'DOWNPAYMENT' AND NEW.downpayment_amount >= v_total THEN
        RAISE EXCEPTION 'DOWNPAYMENT requires a downpayment below total amount %', v_total
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Apply the resort rules before every schedule INSERT or UPDATE.
DROP TRIGGER IF EXISTS trg_schedules_rules ON schedules;
CREATE TRIGGER trg_schedules_rules
    BEFORE INSERT OR UPDATE ON schedules
    FOR EACH ROW EXECUTE FUNCTION validate_schedule_rules();

-- This view joins all four tables and derives the numbers shown in the ledger.
CREATE VIEW v_schedule_details AS
SELECT
    s.schedule_id,
    c.customer_id,
    c.full_name,
    c.email,
    c.phone,
    a.accommodation_id,
    a.name AS accommodation_name,
    a.accommodation_type,
    a.description AS accommodation_description,
    s.booking_kind,
    rt.rate_tier_id,
    rt.tier_name,
    rt.max_persons,
    rt.rate_basis,
    rt.rate_amount AS tier_rate,
    CASE WHEN s.booking_kind = 'EVENT_5HR' THEN 0
         ELSE s.check_out_date - s.check_in_date END AS nights,
    s.check_in_date,
    s.check_out_date,
    to_char(s.check_in_date, 'Dy, YYYY-MM-DD') AS check_in_label,
    to_char(s.check_out_date, 'Dy, YYYY-MM-DD') AS check_out_label,
    CASE WHEN s.booking_kind = 'ROOM_STAY'
         THEN 'Check-in: 1:00 PM / Check-out: 11:00 AM'
         ELSE '5-Hour Event Window' END AS time_window,
    s.person_count,
    CASE WHEN rt.rate_basis = 'PER_NIGHT'
         THEN (s.check_out_date - s.check_in_date) * rt.rate_amount
         ELSE rt.rate_amount END AS total_amount,
    s.downpayment_amount,
    CASE WHEN rt.rate_basis = 'PER_NIGHT'
         THEN (s.check_out_date - s.check_in_date) * rt.rate_amount
         ELSE rt.rate_amount END - s.downpayment_amount AS remaining_balance,
    s.payment_status,
    s.paid_at,
    s.notes,
    s.created_at,
    s.updated_at
FROM schedules s
JOIN customers c ON c.customer_id = s.customer_id
JOIN accommodations a ON a.accommodation_id = s.accommodation_id
JOIN rate_tiers rt ON rt.rate_tier_id = s.rate_tier_id;

-- ----------------------------------------------------------------------------
-- PART 3 - FICTIONAL DUMMY DATA
-- ----------------------------------------------------------------------------

-- Seven accommodations: Room 1-6 plus the exclusive event.
INSERT INTO accommodations (name, accommodation_type, capacity, description) VALUES
    ('Room 1', 'ROOM', 7, 'Room for up to 2 or 7 persons.'),
    ('Room 2', 'ROOM', 7, 'Room for up to 2 or 7 persons.'),
    ('Room 3', 'ROOM', 7, 'Room for up to 2 or 7 persons.'),
    ('Room 4', 'ROOM', 7, 'Room for up to 2 or 7 persons.'),
    ('Room 5', 'ROOM', 7, 'Room for up to 2 or 7 persons.'),
    ('Room 6', 'ROOM', 7, 'Room for up to 2 or 7 persons.'),
    ('Exclusive Resort Event (5 Hours)', 'EVENT', 7,
     'Exclusive 5-hour private resort access — other persons that are not known / uninvited are strictly not allowed inside the resort during an exclusive event.');

-- Twelve room tiers: two price rules for each of the six rooms.
INSERT INTO rate_tiers (accommodation_id, tier_name, max_persons, rate_amount, rate_basis)
SELECT a.accommodation_id, t.tier_name, t.max_persons, t.rate_amount, t.rate_basis
FROM accommodations a
CROSS JOIN (VALUES
    ('Up to 2 persons', 2, 1499.00, 'PER_NIGHT'),
    ('Up to 7 persons', 7, 3499.00, 'PER_NIGHT')
) AS t(tier_name, max_persons, rate_amount, rate_basis)
WHERE a.accommodation_type = 'ROOM';

-- One event tier: ₱9,000 flat for the exclusive 5-hour event.
INSERT INTO rate_tiers (accommodation_id, tier_name, max_persons, rate_amount, rate_basis)
SELECT a.accommodation_id, 'Flat 5-hour event', 7, 9000.00, 'FLAT'
FROM accommodations a
WHERE a.accommodation_type = 'EVENT';

-- Sixteen fictional sample persons with example.com emails.
INSERT INTO customers (full_name, email, phone, address) VALUES
    ('Joshua Garcia', 'joshua.garcia@example.com', '+63 963 464 2360', '12 Banyan Road, Batangas City'),
    ('Peter Parker', 'peter.parker@example.com', '+63 917 123 4567', '8 Acacia Street, Quezon City'),
    ('Lebron James', 'lebron.james@example.com', '+63 918 555 0101', '31 Palm Avenue, Pasay City'),
    ('Stephen Curry', 'stephen.curry@example.com', '+63 939 222 3344', '5 Ocean Drive, Manila'),
    ('Michael Jordan', 'michael.jordan@example.com', '+63 926 777 8899', '17 Narra Lane, Tagaytay City'),
    ('Bruno Mars', 'bruno.mars@example.com', '+63 905 444 1122', '22 Sunset Way, Makati City'),
    ('Michael Jackson', 'michael.jackson@example.com', '+63 912 345 6789', '9 Cedar Court, Antipolo City'),
    ('Daniel Padilla', 'daniel.padilla@example.com', '+63 916 888 2200', '44 Garden Path, Quezon City'),
    ('James Reid', 'james.reid@example.com', '+63 928 600 1414', '3 Fern Avenue, Pasig City'),
    ('Anne Curtis', 'anne.curtis@example.com', '+63 909 300 5050', '26 Mango Road, Mandaluyong City'),
    ('Ivana Alawi', 'ivana.alawi@example.com', '+63 997 121 3131', '14 Seaside Drive, Cavite City'),
    ('Arthur Pacheo', 'arthur.pacheo@example.com', '+63 915 700 8080', '6 Laurel Street, Laguna'),
    ('Arthur Fuentes', 'arthur.fuentes@example.com', '+63 938 400 6060', '18 Mahogany Road, Bulacan'),
    ('Bryan Fury', 'bryan.fury@example.com', '+63 919 250 7070', '2 Driftwood Lane, Subic'),
    ('Paulo Baculinao', 'paulo.baculinao@example.com', '+63 906 111 9090', '29 Baywalk, Manila'),
    ('Arthur Nery', 'arthur.nery@example.com', '+63 921 650 4040', '11 Ipil Street, Cebu City');

-- Twenty sample bookings, including the ₱1,499 / ₱1,000 / ₱499 example.
INSERT INTO schedules
    (customer_id, accommodation_id, rate_tier_id, booking_kind,
     check_in_date, check_out_date, person_count, downpayment_amount,
     payment_status, paid_at, notes)
SELECT c.customer_id, a.accommodation_id, rt.rate_tier_id, v.booking_kind,
       v.check_in_date, v.check_out_date, v.person_count, v.downpayment_amount,
       v.payment_status, v.paid_at, v.notes
FROM (VALUES
    (1, 'joshua.garcia@example.com', 'Room 1', 'Up to 2 persons', 'ROOM_STAY', DATE '2026-11-02', DATE '2026-11-05', 2, 1000.00, 'DOWNPAYMENT', NULL::TIMESTAMP, 'Monday to Thursday arrival'),
    (2, 'peter.parker@example.com', 'Room 2', 'Up to 2 persons', 'ROOM_STAY', DATE '2026-11-03', DATE '2026-11-04', 2, 1000.00, 'DOWNPAYMENT', NULL::TIMESTAMP, 'One night, ₱499 remaining'),
    (3, 'lebron.james@example.com', 'Room 3', 'Up to 7 persons', 'ROOM_STAY', DATE '2026-11-05', DATE '2026-11-08', 5, 3000.00, 'DOWNPAYMENT', NULL::TIMESTAMP, 'Group booking'),
    (4, 'stephen.curry@example.com', 'Room 4', 'Up to 2 persons', 'ROOM_STAY', DATE '2026-11-06', DATE '2026-11-09', 2, 4497.00, 'PAID', TIMESTAMP '2026-10-30 10:15:00', NULL),
    (5, 'michael.jordan@example.com', 'Room 5', 'Up to 7 persons', 'ROOM_STAY', DATE '2026-11-09', DATE '2026-11-12', 6, 3500.00, 'DOWNPAYMENT', NULL::TIMESTAMP, 'Extra bed requested'),
    (6, 'bruno.mars@example.com', 'Room 6', 'Up to 2 persons', 'ROOM_STAY', DATE '2026-11-10', DATE '2026-11-13', 2, 0.00, 'UNPAID', NULL::TIMESTAMP, 'Payment due at check-in'),
    (7, 'michael.jackson@example.com', 'Exclusive Resort Event (5 Hours)', 'Flat 5-hour event', 'EVENT_5HR', DATE '2026-11-14', DATE '2026-11-14', 7, 4500.00, 'DOWNPAYMENT', NULL::TIMESTAMP, 'No outside persons'),
    (8, 'daniel.padilla@example.com', 'Room 1', 'Up to 7 persons', 'ROOM_STAY', DATE '2026-11-15', DATE '2026-11-17', 4, 2500.00, 'DOWNPAYMENT', NULL::TIMESTAMP, 'Family stay'),
    (9, 'james.reid@example.com', 'Room 2', 'Up to 2 persons', 'ROOM_STAY', DATE '2026-11-16', DATE '2026-11-18', 2, 2998.00, 'PAID', TIMESTAMP '2026-11-01 09:40:00', NULL),
    (10, 'anne.curtis@example.com', 'Room 3', 'Up to 7 persons', 'ROOM_STAY', DATE '2026-11-18', DATE '2026-11-22', 7, 5000.00, 'DOWNPAYMENT', NULL::TIMESTAMP, 'Anniversary group'),
    (11, 'ivana.alawi@example.com', 'Room 4', 'Up to 7 persons', 'ROOM_STAY', DATE '2026-11-19', DATE '2026-11-22', 3, 10497.00, 'PAID', TIMESTAMP '2026-11-10 16:20:00', NULL),
    (12, 'arthur.pacheo@example.com', 'Room 5', 'Up to 2 persons', 'ROOM_STAY', DATE '2026-11-22', DATE '2026-11-25', 2, 0.00, 'UNPAID', NULL::TIMESTAMP, 'Awaiting bank transfer'),
    (13, 'arthur.fuentes@example.com', 'Room 6', 'Up to 7 persons', 'ROOM_STAY', DATE '2026-11-23', DATE '2026-11-26', 5, 1000.00, 'DOWNPAYMENT', NULL::TIMESTAMP, 'Downpayment recorded'),
    (14, 'bryan.fury@example.com', 'Exclusive Resort Event (5 Hours)', 'Flat 5-hour event', 'EVENT_5HR', DATE '2026-11-28', DATE '2026-11-28', 6, 9000.00, 'PAID', TIMESTAMP '2026-11-12 14:05:00', 'Private event fully paid'),
    (15, 'paulo.baculinao@example.com', 'Room 1', 'Up to 2 persons', 'ROOM_STAY', DATE '2026-11-29', DATE '2026-12-02', 2, 1000.00, 'DOWNPAYMENT', NULL::TIMESTAMP, NULL),
    (16, 'arthur.nery@example.com', 'Room 2', 'Up to 7 persons', 'ROOM_STAY', DATE '2026-12-01', DATE '2026-12-04', 7, 0.00, 'UNPAID', NULL::TIMESTAMP, 'Corporate booking'),
    (17, 'joshua.garcia@example.com', 'Exclusive Resort Event (5 Hours)', 'Flat 5-hour event', 'EVENT_5HR', DATE '2026-12-05', DATE '2026-12-05', 7, 2000.00, 'DOWNPAYMENT', NULL::TIMESTAMP, 'Birthday event'),
    (18, 'anne.curtis@example.com', 'Room 6', 'Up to 2 persons', 'ROOM_STAY', DATE '2026-12-10', DATE '2026-12-13', 2, 4497.00, 'PAID', TIMESTAMP '2026-11-18 08:50:00', NULL),
    (19, 'lebron.james@example.com', 'Room 4', 'Up to 7 persons', 'ROOM_STAY', DATE '2026-12-15', DATE '2026-12-18', 7, 5000.00, 'DOWNPAYMENT', NULL::TIMESTAMP, 'Team stay'),
    (20, 'ivana.alawi@example.com', 'Exclusive Resort Event (5 Hours)', 'Flat 5-hour event', 'EVENT_5HR', DATE '2026-12-20', DATE '2026-12-20', 5, 0.00, 'UNPAID', NULL::TIMESTAMP, 'Payment reminder sent')
) AS v(ord, email, accommodation_name, tier_name, booking_kind,
       check_in_date, check_out_date, person_count, downpayment_amount,
       payment_status, paid_at, notes)
JOIN customers c ON c.email = v.email
JOIN accommodations a ON a.name = v.accommodation_name
JOIN rate_tiers rt ON rt.accommodation_id = a.accommodation_id AND rt.tier_name = v.tier_name
ORDER BY v.ord;

-- Seed check: expected 7 accommodations, 13 tiers, 16 persons and 20 bookings.
SELECT
    (SELECT count(*) FROM accommodations) AS accommodations,
    (SELECT count(*) FROM rate_tiers) AS rate_tiers,
    (SELECT count(*) FROM customers) AS customers,
    (SELECT count(*) FROM schedules) AS schedules;

-- ----------------------------------------------------------------------------
-- PART 4 - DEMO QUERIES WITH EXPECTED RESULTS
-- ----------------------------------------------------------------------------

-- Q1. SELECT from the view. Expected: 20 rows; Joshua Garcia shows
-- "Mon, 2026-11-02" and "Thu, 2026-11-05" with a 1:00 PM / 11:00 AM window.
SELECT schedule_id, full_name, accommodation_name, check_in_label,
       check_out_label, time_window, payment_status
FROM v_schedule_details
ORDER BY check_in_date, schedule_id;

-- Q2. INNER JOIN written out explicitly. Expected: 20 rows because every
-- schedule must have a matching customer row through its foreign key.
SELECT s.schedule_id, c.full_name, c.phone, s.check_in_date
FROM schedules s
INNER JOIN customers c ON c.customer_id = s.customer_id
ORDER BY s.schedule_id;

-- Q3. LEFT JOIN plus an INSERT of one person with no booking. Expected:
-- 17 rows; the new demo person appears once with no schedule_id.
BEGIN;
INSERT INTO customers (full_name, email, phone, address)
VALUES ('No Booking Demo', 'no.booking.demo@example.com', '+63 917 000 1212', '1 Sample Street');
SELECT c.full_name, s.schedule_id
FROM customers c
LEFT JOIN schedules s ON s.customer_id = c.customer_id
WHERE s.schedule_id IS NULL;
ROLLBACK;

-- Q4. GROUP BY with COUNT and SUM. Expected after seed:
-- DOWNPAYMENT 11 rows / ₱91,475 total / ₱29,500 paid / ₱61,975 remaining;
-- PAID 5 rows / ₱31,489 total / ₱31,489 paid / ₱0 remaining;
-- UNPAID 4 rows / ₱28,491 total / ₱0 paid / ₱28,491 remaining.
SELECT payment_status,
       COUNT(*) AS bookings,
       SUM(total_amount) AS total_estimate_php,
       SUM(downpayment_amount) AS downpayment_paid_php,
       SUM(remaining_balance) AS remaining_balance_php
FROM v_schedule_details
GROUP BY payment_status
ORDER BY payment_status;

-- Q5. The required money example. Expected: Peter Parker, 1 night,
-- ₱1,499 total, ₱1,000 downpayment, ₱499 remaining, DOWNPAYMENT.
SELECT full_name, nights, total_amount, downpayment_amount,
       remaining_balance, payment_status
FROM v_schedule_details
WHERE full_name = 'Peter Parker';

-- Q6. INSERT, UPDATE and DELETE demo. Expected inside the transaction:
-- 1 new person, 1 new booking with ₱2,998 total and ₱1,000 downpayment,
-- then PAID with ₱2,998 downpayment / ₱0 remaining, then both rows removed.
-- ROLLBACK keeps the seed counts unchanged for the next run.
BEGIN;

INSERT INTO customers (full_name, email, phone, address)
VALUES ('Demo Guest', 'demo.guest@example.com', '+63 917 000 3434', '2 Demo Road');

INSERT INTO schedules
    (customer_id, accommodation_id, rate_tier_id, booking_kind,
     check_in_date, check_out_date, person_count, downpayment_amount,
     payment_status, paid_at, notes)
SELECT c.customer_id, a.accommodation_id, rt.rate_tier_id, 'ROOM_STAY',
       DATE '2027-03-10', DATE '2027-03-12', 2, 1000.00,
       'DOWNPAYMENT', NULL, 'Two-night CRUD demo'
FROM customers c
CROSS JOIN accommodations a
JOIN rate_tiers rt ON rt.accommodation_id = a.accommodation_id
WHERE c.email = 'demo.guest@example.com'
  AND a.name = 'Room 4'
  AND rt.tier_name = 'Up to 2 persons';

SELECT full_name, total_amount, downpayment_amount, remaining_balance, payment_status
FROM v_schedule_details
WHERE full_name = 'Demo Guest';

UPDATE schedules s
SET payment_status = 'PAID',
    downpayment_amount = v.total_amount,
    paid_at = LOCALTIMESTAMP
FROM v_schedule_details v
WHERE s.schedule_id = v.schedule_id
  AND v.full_name = 'Demo Guest';

SELECT full_name, total_amount, downpayment_amount, remaining_balance, payment_status
FROM v_schedule_details
WHERE full_name = 'Demo Guest';

DELETE FROM schedules
WHERE customer_id = (SELECT customer_id FROM customers WHERE email = 'demo.guest@example.com');

DELETE FROM customers
WHERE email = 'demo.guest@example.com';

ROLLBACK;

-- Final check after the demo: expected 7 / 13 / 16 / 20 again.
SELECT
    (SELECT count(*) FROM accommodations) AS accommodations,
    (SELECT count(*) FROM rate_tiers) AS rate_tiers,
    (SELECT count(*) FROM customers) AS customers,
    (SELECT count(*) FROM schedules) AS schedules;
