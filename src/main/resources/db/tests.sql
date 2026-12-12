-- ============================================================================
-- MOVIE TICKET BOOKING SYSTEM - CONSTRAINT VERIFICATION TESTS (db/tests.sql)
-- Prerequisite: Run schema.sql and seed.sql first.
-- IMPORTANT: Highlight and run ONE test block at a time!
-- ============================================================================


-- ----------------------------------------------------------------------------
-- TEST 1: A second active claim on the same show seat
-- EXPECTED RESULT: FAILS with ERROR: duplicate key value violates unique
--                  constraint "uq_booking_seats_active_seat" (SQLSTATE 23505)
-- ----------------------------------------------------------------------------
BEGIN;

-- Seat C1 on Show 1 is already CONFIRMED in BK-2026-CONF01 (and B1 is HELD in BK-2026-PEND02).
-- Attempting to insert a new HELD claim on Seat B1 for Show 1 must fail:
INSERT INTO public.booking_seats (booking_id, show_seat_id, show_id, price, status)
SELECT
    b.booking_id,
    ss.show_seat_id,
    b.show_id,
    ss.price,
    'HELD'
FROM public.bookings b
         JOIN public.show_seats ss ON ss.show_id = b.show_id
         JOIN public.seats s ON s.seat_id = ss.seat_id
WHERE b.booking_reference = 'BK-2026-PEND02'
  AND s.row_label = 'B'
  AND s.seat_number = 1;

ROLLBACK;


-- ----------------------------------------------------------------------------
-- TEST 2: A new claim on that seat after the first is RELEASED (MUST SUCCEED)
-- EXPECTED RESULT: SUCCEEDS (1 row updated, 1 row inserted), then rolls back
-- ----------------------------------------------------------------------------
BEGIN;

-- Step 1: Release Seat B1 from the existing PENDING booking
UPDATE public.booking_seats bs
SET status = 'RELEASED'
    FROM public.bookings b, public.show_seats ss, public.seats s
WHERE bs.booking_id = b.booking_id
  AND bs.show_seat_id = ss.show_seat_id
  AND ss.seat_id = s.seat_id
  AND b.booking_reference = 'BK-2026-PEND02'
  AND s.row_label = 'B'
  AND s.seat_number = 1;

-- Step 2: Re-claim the newly released Seat B1 under a fresh PENDING booking (must succeed!)
WITH new_booking AS (
INSERT INTO public.bookings (
    user_id, show_id, booking_reference, total_amount, status, hold_expires_at
)
SELECT
    user_id, show_id, 'BK-TEST-RECLAIM', 250.00, 'PENDING', NOW() + INTERVAL '10 minutes'
FROM public.bookings
WHERE booking_reference = 'BK-2026-PEND02'
    RETURNING booking_id, show_id
    )
INSERT INTO public.booking_seats (booking_id, show_seat_id, show_id, price, status)
SELECT
    nb.booking_id,
    ss.show_seat_id,
    nb.show_id,
    ss.price,
    'HELD'
FROM new_booking nb
         JOIN public.show_seats ss ON ss.show_id = nb.show_id
         JOIN public.seats s ON s.seat_id = ss.seat_id
WHERE s.row_label = 'B'
  AND s.seat_number = 1;

ROLLBACK;


-- ----------------------------------------------------------------------------
-- TEST 3: A booking_seats row whose show differs from its booking's show
-- EXPECTED RESULT: FAILS with ERROR: insert or update on table "booking_seats"
--                  violates foreign key constraint "fk_booking_seats_booking_show"
--                  (or "fk_booking_seats_inventory_show") (SQLSTATE 23503)
-- ----------------------------------------------------------------------------
BEGIN;

-- BK-2026-PEND02 belongs to Show 1, while we pick an available seat (D5) from Show 2:
INSERT INTO public.booking_seats (booking_id, show_seat_id, show_id, price, status)
SELECT
    b.booking_id,
    ss2.show_seat_id,
    ss2.show_id, -- Show 2 (mismatches booking's Show 1!)
    ss2.price,
    'HELD'
FROM public.bookings b
         CROSS JOIN (
    SELECT ss.show_seat_id, ss.show_id, ss.price
    FROM public.show_seats ss
             JOIN public.seats s ON s.seat_id = ss.seat_id
    WHERE ss.show_id <> (SELECT show_id FROM public.bookings WHERE booking_reference = 'BK-2026-PEND02')
      AND s.row_label = 'D'
      AND s.seat_number = 5
        LIMIT 1
) ss2
WHERE b.booking_reference = 'BK-2026-PEND02';

ROLLBACK;


-- ----------------------------------------------------------------------------
-- TEST 4: Invalid status value -> status = 'BOOKD'
-- EXPECTED RESULT: FAILS with ERROR: new row for relation "booking_seats"
--                  violates check constraint "ck_booking_seats_status" (SQLSTATE 23514)
-- ----------------------------------------------------------------------------
BEGIN;

INSERT INTO public.booking_seats (booking_id, show_seat_id, show_id, price, status)
SELECT
    b.booking_id,
    ss.show_seat_id,
    b.show_id,
    ss.price,
    'BOOKD' -- Typo / invalid status
FROM public.bookings b
         JOIN public.show_seats ss ON ss.show_id = b.show_id
         JOIN public.seats s ON s.seat_id = ss.seat_id
WHERE b.booking_reference = 'BK-2026-PEND02'
  AND s.row_label = 'D'
  AND s.seat_number = 5;

ROLLBACK;


-- ----------------------------------------------------------------------------
-- TEST 5: A duplicate seat in the same screen
-- EXPECTED RESULT: FAILS with ERROR: duplicate key value violates unique
--                  constraint "uq_seats_screen_position" (SQLSTATE 23505)
-- ----------------------------------------------------------------------------
BEGIN;

-- Seat A1 already exists on Audi 1 (IMAX) from seed.sql:
INSERT INTO public.seats (screen_id, row_label, seat_number, seat_type)
SELECT screen_id, 'A', 1, 'REGULAR'
FROM public.screens
WHERE screen_name = 'Audi 1 (IMAX)';

ROLLBACK;


-- ----------------------------------------------------------------------------
-- TEST 6: A negative price
-- EXPECTED RESULT: FAILS with ERROR: new row for relation "show_seats"
--                  violates check constraint "ck_show_seats_price" (SQLSTATE 23514)
-- ----------------------------------------------------------------------------
BEGIN;

UPDATE public.show_seats
SET price = -50.00
WHERE show_seat_id = (SELECT MIN(show_seat_id) FROM public.show_seats);

ROLLBACK;


-- ----------------------------------------------------------------------------
-- TEST 7: A show whose end_time is before start_time
-- EXPECTED RESULT: FAILS with ERROR: new row for relation "shows"
--                  violates check constraint "ck_shows_valid_time" (SQLSTATE 23514)
-- ----------------------------------------------------------------------------
BEGIN;

INSERT INTO public.shows (movie_id, screen_id, start_time, end_time, status)
VALUES (
           (SELECT movie_id FROM public.movies LIMIT 1),
       (SELECT screen_id FROM public.screens LIMIT 1),
    NOW() + INTERVAL '5 days 18 hours',
    NOW() + INTERVAL '5 days 15 hours', -- 3 hours BEFORE start_time!
    'SCHEDULED'
    );

ROLLBACK;


-- ----------------------------------------------------------------------------
-- TEST 8: Overlapping shows on one screen (and a back-to-back show that must succeed)
-- EXPECTED RESULT:
--   Step 1: FAILS with ERROR: conflicting key value violates exclusion constraint
--           (SQLSTATE 23P01)
--   Step 2: SUCCEEDS (1 row inserted) for exact back-to-back timing, then rolls back
-- ----------------------------------------------------------------------------
-- Step 1: Attempt to schedule a show that overlaps an existing show on the same screen
BEGIN;

INSERT INTO public.shows (movie_id, screen_id, start_time, end_time, status)
SELECT
    movie_id,
    screen_id,
    start_time + INTERVAL '30 minutes', -- Starts 30 mins after existing show begins (overlap!)
    end_time + INTERVAL '30 minutes',
    'SCHEDULED'
FROM public.shows
WHERE status <> 'CANCELLED'
    LIMIT 1;

ROLLBACK;

-- Step 2: Schedule a back-to-back show starting at the exact end_time of an existing show (MUST SUCCEED)
BEGIN;

WITH target_show AS (
    SELECT movie_id, screen_id, MAX(end_time) AS last_end_time
    FROM public.shows
    WHERE status <> 'CANCELLED'
    GROUP BY movie_id, screen_id
    LIMIT 1
    )
INSERT INTO public.shows (movie_id, screen_id, start_time, end_time, status)
SELECT
    movie_id,
    screen_id,
    last_end_time, -- Exact back-to-back start time (valid for half-open [start, end) ranges)
    last_end_time + INTERVAL '2 hours 30 minutes',
    'SCHEDULED'
FROM target_show;

ROLLBACK;


-- ----------------------------------------------------------------------------
-- TEST 9: A PENDING booking with no hold_expires_at
-- EXPECTED RESULT: FAILS with ERROR: new row for relation "bookings"
--                  violates check constraint (SQLSTATE 23514)
-- ----------------------------------------------------------------------------
BEGIN;

INSERT INTO public.bookings (
    user_id, show_id, booking_reference, total_amount, status, hold_expires_at
)
SELECT
    user_id,
    show_id,
    'BK-TEST-NO-EXPIRY',
    250.00,
    'PENDING',
    NULL -- Invalid: PENDING bookings must specify hold_expires_at
FROM public.bookings
         LIMIT 1;

ROLLBACK;


-- ----------------------------------------------------------------------------
-- TEST 10: A second SUCCESS payment for the same booking
-- EXPECTED RESULT: FAILS with ERROR: duplicate key value violates unique
--                  constraint (SQLSTATE 23505)
-- ----------------------------------------------------------------------------
BEGIN;

-- Assumes BK-2026-CONF01 already has a SUCCESS payment from seed.sql
-- (If not seeded, the first INSERT establishes it and the second INSERT triggers the error)
INSERT INTO public.payments (
    booking_id, amount, payment_method, transaction_reference, status
)
SELECT
    booking_id,
    total_amount,
    'UPI',
    'TXN-TEST-DUP-01',
    'SUCCESS'
FROM public.bookings
WHERE booking_reference = 'BK-2026-CONF01';

INSERT INTO public.payments (
    booking_id, amount, payment_method, transaction_reference, status
)
SELECT
    booking_id,
    total_amount,
    'CARD',
    'TXN-TEST-DUP-02',
    'SUCCESS'
FROM public.bookings
WHERE booking_reference = 'BK-2026-CONF01';

ROLLBACK;
