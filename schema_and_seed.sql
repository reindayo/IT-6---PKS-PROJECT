-- ============================================================================
-- PK's Resort - schema and seed data (beginner-friendly PostgreSQL)
-- Run this file with: psql -U postgres -d pks_resort -f schema_and_seed.sql
--
-- This file resets the four tables every time, so it is safe to run again.
-- It uses plain, teachable PostgreSQL types: SERIAL, INTEGER, VARCHAR, TEXT,
-- NUMERIC(10,2), DATE, TIMESTAMP and BOOLEAN.
-- ============================================================================

-- Drop the reporting view before the tables because the view reads all four tables.
DROP VIEW IF EXISTS v_schedule_details;

-- Drop child tables before parent tables so the foreign keys do not block the reset.
DROP TABLE IF EXISTS schedules CASCADE;
DROP TABLE IF EXISTS rate_tiers CASCADE;
DROP TABLE IF EXISTS customers CASCADE;
DROP TABLE IF EXISTS accommodations CASCADE;

-- Drop old function versions so this file can replace an earlier database completely.
DROP FUNCTION IF EXISTS validate_schedule_rules() CASCADE;
DROP FUNCTION IF EXISTS set_updated_at() CASCADE;

-- ----------------------------------------------------------------------------
-- 1. accommodations: the six rooms plus the exclusive 5-hour event.
-- ----------------------------------------------------------------------------
CREATE TABLE accommodations (
    -- accommodation_id is the primary key; SERIAL makes a new number for each row.
    accommodation_id SERIAL PRIMARY KEY,

    -- name is the human-readable label shown in the booking form.
    name VARCHAR(100) NOT NULL,

    -- accommodation_type says whether this is a ROOM or the EVENT.
    accommodation_type VARCHAR(20) NOT NULL,

    -- capacity is the largest number of persons the place can hold.
    capacity INTEGER NOT NULL,

    -- description stores the room note or the exact exclusive-event rule.
    description TEXT NOT NULL,

    -- is_active lets an old room be retired without deleting booking history.
    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    -- created_at records when the accommodation was added.
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- This constraint stops two accommodations from having the same name.
    CONSTRAINT uq_accommodation_name UNIQUE (name),

    -- This constraint allows only the two accommodation types used by the resort.
    CONSTRAINT chk_accommodation_type CHECK (accommodation_type IN ('ROOM', 'EVENT')),

    -- This constraint keeps capacity between 1 and 7 persons.
    CONSTRAINT chk_accommodation_capacity CHECK (capacity BETWEEN 1 AND 7)
);

-- ----------------------------------------------------------------------------
-- 2. rate_tiers: the ₱1,499, ₱3,499 and ₱9,000 price rules.
-- ----------------------------------------------------------------------------
CREATE TABLE rate_tiers (
    -- rate_tier_id is the primary key for one price rule.
    rate_tier_id SERIAL PRIMARY KEY,

    -- accommodation_id points to the room or event this price belongs to.
    accommodation_id INTEGER NOT NULL,

    -- tier_name is the exact label shown in the form.
    tier_name VARCHAR(100) NOT NULL,

    -- max_persons is the highest person count allowed by this tier.
    max_persons INTEGER NOT NULL,

    -- rate_amount stores Philippine pesos exactly, with two decimal places.
    rate_amount NUMERIC(10,2) NOT NULL,

    -- rate_basis says PER_NIGHT for rooms or FLAT for the exclusive event.
    rate_basis VARCHAR(20) NOT NULL,

    -- is_active lets an old price be retired without deleting booking history.
    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    -- created_at records when the price rule was added.
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- This foreign key removes a tier if its accommodation is removed.
    CONSTRAINT fk_rate_tiers_accommodation
        FOREIGN KEY (accommodation_id) REFERENCES accommodations (accommodation_id) ON DELETE CASCADE,

    -- This constraint prevents duplicate tier names under the same accommodation.
    CONSTRAINT uq_rate_tier_per_accommodation UNIQUE (accommodation_id, tier_name),

    -- This constraint keeps the person limit between 1 and 7.
    CONSTRAINT chk_rate_tier_max_persons CHECK (max_persons BETWEEN 1 AND 7),

    -- This constraint rejects zero or negative prices.
    CONSTRAINT chk_rate_amount_positive CHECK (rate_amount > 0),

    -- This constraint allows only PER_NIGHT or FLAT pricing.
    CONSTRAINT chk_rate_basis CHECK (rate_basis IN ('PER_NIGHT', 'FLAT'))
);

-- ----------------------------------------------------------------------------
-- 3. customers: the persons stored once and shown as "Persons" in the UI.
-- ----------------------------------------------------------------------------
CREATE TABLE customers (
    -- customer_id is the primary key for one person.
    customer_id SERIAL PRIMARY KEY,

    -- full_name is the person's complete name.
    full_name VARCHAR(100) NOT NULL,

    -- email is stored in lowercase and is used as the unique contact key.
    email VARCHAR(180) NOT NULL,

    -- phone stores a Philippine mobile number with spaces allowed.
    phone VARCHAR(20) NOT NULL,

    -- address is optional contact information.
    address VARCHAR(200),

    -- created_at records when the person was added.
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- updated_at records the last edit to the person.
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- This constraint stops two persons from sharing an email address.
    CONSTRAINT uq_customer_email UNIQUE (email),

    -- This constraint keeps names between 2 and 100 characters after trimming spaces.
    CONSTRAINT chk_customer_name CHECK (length(trim(full_name)) BETWEEN 2 AND 100),

    -- This constraint forces emails to be lowercase so lookups are predictable.
    CONSTRAINT chk_customer_email_lowercase CHECK (email = lower(email)),

    -- This constraint keeps phone text within a sensible length.
    CONSTRAINT chk_customer_phone_length CHECK (length(trim(phone)) BETWEEN 7 AND 20)
);

-- ----------------------------------------------------------------------------
-- 4. schedules: one booking links one person, one place and one rate tier.
-- ----------------------------------------------------------------------------
CREATE TABLE schedules (
    -- schedule_id is the primary key for one booking.
    schedule_id SERIAL PRIMARY KEY,

    -- customer_id points to the person who booked.
    customer_id INTEGER NOT NULL,

    -- accommodation_id points to the room or event being booked.
    accommodation_id INTEGER NOT NULL,

    -- rate_tier_id points to the price rule chosen for this booking.
    rate_tier_id INTEGER NOT NULL,

    -- booking_kind tells the rules whether this is a room stay or a 5-hour event.
    booking_kind VARCHAR(20) NOT NULL,

    -- check_in_date is the first calendar day of the booking.
    check_in_date DATE NOT NULL,

    -- check_out_date is the room checkout day, or the same day for an event.
    check_out_date DATE NOT NULL,

    -- person_count is how many persons are included in this booking.
    person_count INTEGER NOT NULL,

    -- downpayment_amount is the peso amount already paid.
    downpayment_amount NUMERIC(10,2) NOT NULL DEFAULT 0,

    -- payment_status is exactly UNPAID, DOWNPAYMENT or PAID.
    payment_status VARCHAR(20) NOT NULL,

    -- paid_at is filled only when the booking is fully paid.
    paid_at TIMESTAMP,

    -- notes holds optional clerk reminders.
    notes TEXT,

    -- created_at records when the booking was made.
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- updated_at records the last edit to the booking.
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- This foreign key protects person history: a person with bookings cannot be deleted.
    CONSTRAINT fk_schedules_customer
        FOREIGN KEY (customer_id) REFERENCES customers (customer_id) ON DELETE RESTRICT,

    -- This foreign key protects accommodation history from accidental deletion.
    CONSTRAINT fk_schedules_accommodation
        FOREIGN KEY (accommodation_id) REFERENCES accommodations (accommodation_id) ON DELETE RESTRICT,

    -- This foreign key protects the chosen price rule from accidental deletion.
    CONSTRAINT fk_schedules_rate_tier
        FOREIGN KEY (rate_tier_id) REFERENCES rate_tiers (rate_tier_id) ON DELETE RESTRICT,

    -- This constraint allows only the two booking kinds used by the resort.
    CONSTRAINT chk_booking_kind CHECK (booking_kind IN ('ROOM_STAY', 'EVENT_5HR')),

    -- This constraint keeps person_count between 1 and 7.
    CONSTRAINT chk_schedule_person_count CHECK (person_count BETWEEN 1 AND 7),

    -- This constraint rejects negative downpayments.
    CONSTRAINT chk_downpayment_nonnegative CHECK (downpayment_amount >= 0),

    -- This constraint allows only the three exact payment statuses.
    CONSTRAINT chk_payment_status CHECK (payment_status IN ('UNPAID', 'DOWNPAYMENT', 'PAID')),

    -- This constraint keeps status, downpayment and paid_at in agreement.
    CONSTRAINT chk_payment_consistency CHECK (
        (payment_status = 'UNPAID' AND downpayment_amount = 0 AND paid_at IS NULL) OR
        (payment_status = 'DOWNPAYMENT' AND downpayment_amount > 0 AND paid_at IS NULL) OR
        (payment_status = 'PAID' AND downpayment_amount > 0 AND paid_at IS NOT NULL)
    ),

    -- This constraint stops the exact same person/place/check-in row twice.
    CONSTRAINT uq_schedule_slot UNIQUE (customer_id, accommodation_id, check_in_date)
);

-- ----------------------------------------------------------------------------
-- 5. Indexes: small lookup helpers for the filters used by the ledger.
-- ----------------------------------------------------------------------------

-- This index makes lookups by accommodation fast.
CREATE INDEX idx_rate_tiers_accommodation ON rate_tiers (accommodation_id);

-- This index makes "All persons" filtering fast.
CREATE INDEX idx_schedules_customer ON schedules (customer_id);

-- This index makes accommodation-based date checks fast.
CREATE INDEX idx_schedules_accommodation ON schedules (accommodation_id);

-- This index makes price-rule lookups fast.
CREATE INDEX idx_schedules_rate_tier ON schedules (rate_tier_id);

-- This index makes check-in date filtering fast.
CREATE INDEX idx_schedules_check_in ON schedules (check_in_date);

-- This index makes payment-status filtering fast.
CREATE INDEX idx_schedules_payment ON schedules (payment_status);

-- This composite index speeds up status plus date filtering together.
CREATE INDEX idx_schedules_payment_dates ON schedules (payment_status, check_in_date);

-- ----------------------------------------------------------------------------
-- 6. Trigger function: keep updated_at accurate.
-- ----------------------------------------------------------------------------

-- This function runs before an UPDATE and refreshes the updated_at column.
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS TRIGGER AS $$
BEGIN
    -- Set the edit time to the database's current timestamp.
    NEW.updated_at := CURRENT_TIMESTAMP;
    -- Return the changed row so PostgreSQL can save it.
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- This trigger applies set_updated_at() to customers.
DROP TRIGGER IF EXISTS trg_customers_updated_at ON customers;
CREATE TRIGGER trg_customers_updated_at
    BEFORE UPDATE ON customers
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- This trigger applies set_updated_at() to schedules.
DROP TRIGGER IF EXISTS trg_schedules_updated_at ON schedules;
CREATE TRIGGER trg_schedules_updated_at
    BEFORE UPDATE ON schedules
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- ----------------------------------------------------------------------------
-- 7. Trigger function: enforce resort rules in the database.
-- ----------------------------------------------------------------------------

-- This function checks tier, dates, person count, money and double-booking.
-- It is deliberately written as simple IF statements so it is easy to explain.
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

    -- Stop a booking if the chosen price rule is missing or inactive.
    IF NOT FOUND THEN
        RAISE EXCEPTION 'rate tier % is missing or inactive', NEW.rate_tier_id
            USING ERRCODE = '23503';
    END IF;

    -- Stop a mismatched accommodation and price-rule pair.
    IF NEW.accommodation_id <> v_tier_accommodation_id THEN
        RAISE EXCEPTION 'the selected price rule does not belong to this accommodation'
            USING ERRCODE = '23514';
    END IF;

    -- Room stays need a checkout day after check-in and a per-night rate.
    IF NEW.booking_kind = 'ROOM_STAY' THEN
        IF v_accommodation_type <> 'ROOM' OR v_rate_basis <> 'PER_NIGHT' THEN
            RAISE EXCEPTION 'room stays require an active ROOM per-night rate tier'
                USING ERRCODE = '23514';
        END IF;

        IF NEW.check_out_date <= NEW.check_in_date THEN
            RAISE EXCEPTION 'room check-out must be after check-in'
                USING ERRCODE = '23514';
        END IF;

        -- A room total is nights multiplied by the nightly rate.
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

        -- An event total is the single flat rate.
        v_total := v_rate_amount;
    END IF;

    -- Stop double-booking. Rooms use [check-in, check-out); events use one day.
    -- SQLSTATE 23505 maps to HTTP 409 in server.js because this is a conflict.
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

    -- Stop a person count larger than the tier allows.
    IF NEW.person_count > v_max_persons THEN
        RAISE EXCEPTION 'person_count cannot exceed tier limit %', v_max_persons
            USING ERRCODE = '23514';
    END IF;

    -- Stop a downpayment larger than the derived total.
    IF NEW.downpayment_amount > v_total THEN
        RAISE EXCEPTION 'downpayment_amount cannot exceed total amount %', v_total
            USING ERRCODE = '23514';
    END IF;

    -- PAID means the full total has been paid.
    IF NEW.payment_status = 'PAID' AND NEW.downpayment_amount <> v_total THEN
        RAISE EXCEPTION 'PAID requires downpayment_amount to equal total amount %', v_total
            USING ERRCODE = '23514';
    END IF;

    -- DOWNPAYMENT means a partial amount, not zero and not the full total.
    IF NEW.payment_status = 'DOWNPAYMENT' AND NEW.downpayment_amount >= v_total THEN
        RAISE EXCEPTION 'DOWNPAYMENT requires a downpayment below total amount %', v_total
            USING ERRCODE = '23514';
    END IF;

    -- Return the valid row so PostgreSQL can save it.
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- This trigger applies the resort rules before INSERT and UPDATE on schedules.
DROP TRIGGER IF EXISTS trg_schedules_rules ON schedules;
CREATE TRIGGER trg_schedules_rules
    BEFORE INSERT OR UPDATE ON schedules
    FOR EACH ROW EXECUTE FUNCTION validate_schedule_rules();

-- ----------------------------------------------------------------------------
-- 8. v_schedule_details: one joined view for the API and the ledger.
-- ----------------------------------------------------------------------------

-- This view joins all four tables and derives nights, totals and labels.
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
-- 9. Seed data: fictional sample records only.
-- ----------------------------------------------------------------------------

-- This INSERT adds the six rooms and the one exclusive event.
INSERT INTO accommodations (name, accommodation_type, capacity, description) VALUES
    ('Room 1', 'ROOM', 7, 'Room for up to 2 or 7 persons.'),
    ('Room 2', 'ROOM', 7, 'Room for up to 2 or 7 persons.'),
    ('Room 3', 'ROOM', 7, 'Room for up to 2 or 7 persons.'),
    ('Room 4', 'ROOM', 7, 'Room for up to 2 or 7 persons.'),
    ('Room 5', 'ROOM', 7, 'Room for up to 2 or 7 persons.'),
    ('Room 6', 'ROOM', 7, 'Room for up to 2 or 7 persons.'),
    ('Exclusive Resort Event (5 Hours)', 'EVENT', 7,
     'Exclusive 5-hour private resort access — other persons that are not known / uninvited are strictly not allowed inside the resort during an exclusive event.');

-- This INSERT adds two per-night tiers for each room (6 rooms x 2 tiers = 12).
INSERT INTO rate_tiers (accommodation_id, tier_name, max_persons, rate_amount, rate_basis)
SELECT a.accommodation_id, t.tier_name, t.max_persons, t.rate_amount, t.rate_basis
FROM accommodations a
CROSS JOIN (VALUES
    ('Up to 2 persons', 2, 1499.00, 'PER_NIGHT'),
    ('Up to 7 persons', 7, 3499.00, 'PER_NIGHT')
) AS t(tier_name, max_persons, rate_amount, rate_basis)
WHERE a.accommodation_type = 'ROOM';

-- This INSERT adds the flat ₱9,000 tier for the exclusive event (1 more tier).
INSERT INTO rate_tiers (accommodation_id, tier_name, max_persons, rate_amount, rate_basis)
SELECT a.accommodation_id, 'Flat 5-hour event', 7, 9000.00, 'FLAT'
FROM accommodations a
WHERE a.accommodation_type = 'EVENT';

-- This INSERT adds the 16 fictional sample persons used in the demo.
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

-- This INSERT adds 20 sample bookings by looking up IDs from readable names.
-- It includes the ₱1,499 / ₱1,000 / ₱499 DOWNPAYMENT example for Peter Parker.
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

-- This final SELECT is the quick seed check: expect 7, 13, 16 and 20.
SELECT
    (SELECT count(*) FROM accommodations) AS accommodations,
    (SELECT count(*) FROM rate_tiers) AS rate_tiers,
    (SELECT count(*) FROM customers) AS customers,
    (SELECT count(*) FROM schedules) AS schedules;
