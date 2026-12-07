-- ============================================================================
-- MOVIE TICKET BOOKING SYSTEM - COMPLETE SEED DATA (seed.sql)
-- Run after schema.sql on an empty database.
-- NOTE: In queries sorting bookings by recency (e.g. Query b), always use
--       ORDER BY b.created_at DESC, b.booking_id DESC as a deterministic tiebreaker.
-- ============================================================================

BEGIN;

WITH
-- 1. USERS (1 USER, 1 ADMIN with fake bcrypt hashes)
ins_users AS (
INSERT INTO public.users (full_name, email, phone, password_hash, role)
VALUES
    (
    'Amit Sharma',
    'amit.sharma@example.com',
    '+919876543210',
    '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewdBPj4J/HS.iK8.',
    'USER'
    ),
    (
    'Priya Das',
    'priya.admin@example.com',
    '+919876543211',
    '$2b$12$eImiTXuWVxfM37uY4JANjQ==FakeAdminHashValueForTestingOnly00',
    'ADMIN'
    )
    RETURNING user_id, email
    ),

-- 2. MOVIES (2 movies)
    ins_movies AS (
INSERT INTO public.movies (title, description, duration_minutes, language, genre, release_date, rating, status)
VALUES
    (
    'Dune: Part Two',
    'Paul Atreides unites with Chani and the Fremen while seeking revenge against the conspirators who destroyed his family.',
    166,
    'English',
    'Sci-Fi, Adventure',
    '2026-11-20',
    8.8,
    'NOW_SHOWING'
    ),
    (
    'Kalki 2898 AD: Sequel',
    'A modern-day avatar of Vishnu descends to Earth to protect the world from evil forces in a dystopian future.',
    175,
    'Hindi',
    'Sci-Fi, Action',
    '2026-12-25',
    NULL,
    'COMING_SOON'
    )
    RETURNING movie_id, title
    ),

-- 3. THEATRE (1 theatre)
    ins_theatre AS (
INSERT INTO public.theatres (name, address, city)
VALUES ('INOX South City Mall', '375 Prince Anwar Shah Road, Jadavpur', 'Kolkata')
    RETURNING theatre_id
    ),

-- 4. SCREEN (1 screen)
    ins_screen AS (
INSERT INTO public.screens (theatre_id, screen_name)
SELECT theatre_id, 'Audi 1 (IMAX)'
FROM ins_theatre
    RETURNING screen_id
    ),

-- 5. SEATS (20 seats: Rows A & B = REGULAR, Rows C & D = PREMIUM)
    ins_seats AS (
INSERT INTO public.seats (screen_id, row_label, seat_number, seat_type)
SELECT
    sc.screen_id,
    r.row_label,
    n.seat_number,
    CASE
    WHEN r.row_label IN ('A', 'B') THEN 'REGULAR'
    ELSE 'PREMIUM'
    END
FROM ins_screen sc
    CROSS JOIN (VALUES ('A'), ('B'), ('C'), ('D')) AS r(row_label)
    CROSS JOIN generate_series(1, 5) AS n(seat_number)
    RETURNING seat_id, screen_id, row_label, seat_number, seat_type
    ),

-- 6. SHOWS (2 non-overlapping scheduled shows on the same screen)
    ins_shows AS (
INSERT INTO public.shows (movie_id, screen_id, start_time, end_time, status)
SELECT
    m.movie_id,
    sc.screen_id,
    t.start_time,
    t.end_time,
    'SCHEDULED'
FROM ins_movies m
    CROSS JOIN ins_screen sc
    CROSS JOIN (
    VALUES
    (NOW() + INTERVAL '1 day 14 hours', NOW() + INTERVAL '1 day 17 hours'),
    (NOW() + INTERVAL '1 day 18 hours', NOW() + INTERVAL '1 day 21 hours')
    ) AS t(start_time, end_time)
WHERE m.title = 'Dune: Part Two'
    RETURNING show_id, start_time
    ),

-- 7. SHOW_SEATS (Generated via INSERT ... SELECT from the screen's 20 seats)
    ins_show_seats AS (
INSERT INTO public.show_seats (show_id, seat_id, price)
SELECT
    sh.show_id,
    st.seat_id,
    CASE st.seat_type
    WHEN 'REGULAR' THEN 250.00
    ELSE 400.00
    END
FROM ins_shows sh
    CROSS JOIN ins_seats st
    RETURNING show_seat_id, show_id, seat_id, price
    ),

-- Target first show and regular user for the 4 sample bookings
    target_show AS (
SELECT show_id FROM ins_shows ORDER BY start_time ASC LIMIT 1
    ),
    target_user AS (
SELECT user_id FROM ins_users WHERE email = 'amit.sharma@example.com'
    ),

-- 8. BOOKINGS (CONFIRMED, PENDING, CANCELLED, EXPIRED for the same show)
    ins_bookings AS (
INSERT INTO public.bookings (
    user_id, show_id, booking_reference, total_amount, status, hold_expires_at, confirmed_at, created_at
)
SELECT
    u.user_id,
    s.show_id,
    b.ref,
    b.amount,
    b.status,
    b.hold_exp,
    b.conf_at,
    b.created_at
FROM target_user u
    CROSS JOIN target_show s
    CROSS JOIN (
    VALUES
    ('BK-2026-CONF01', 800.00, 'CONFIRMED', NOW() - INTERVAL '5 minutes', NOW() - INTERVAL '2 minutes', NOW() - INTERVAL '15 minutes'),
    ('BK-2026-PEND02', 500.00, 'PENDING',   NOW() + INTERVAL '10 minutes', NULL,                        NOW() - INTERVAL '1 minute'),
    ('BK-2026-CANC03', 250.00, 'CANCELLED', NOW() - INTERVAL '30 minutes', NULL,                        NOW() - INTERVAL '40 minutes'),
    ('BK-2026-EXP04',  250.00, 'EXPIRED',   NOW() - INTERVAL '15 minutes', NULL,                        NOW() - INTERVAL '25 minutes')
    ) AS b(ref, amount, status, hold_exp, conf_at, created_at)
    RETURNING booking_id, show_id, booking_reference
    ),

-- 9. BOOKING_SEATS
--    - C1, C2 -> CONFIRMED (locked)
--    - B1, B2 -> HELD (locked until hold_expires_at)
--    - A1     -> RELEASED (available again)
--    - A2     -> RELEASED (available again)
    ins_booking_seats AS (
INSERT INTO public.booking_seats (booking_id, show_seat_id, show_id, price, status)
SELECT
    bk.booking_id,
    ss.show_seat_id,
    bk.show_id,
    ss.price,
    CASE bk.booking_reference
    WHEN 'BK-2026-CONF01' THEN 'CONFIRMED'
    WHEN 'BK-2026-PEND02' THEN 'HELD'
    ELSE 'RELEASED'
    END
FROM ins_bookings bk
    JOIN ins_show_seats ss ON ss.show_id = bk.show_id
    JOIN ins_seats st ON st.seat_id = ss.seat_id
WHERE
    (bk.booking_reference = 'BK-2026-CONF01' AND st.row_label = 'C' AND st.seat_number IN (1, 2))
   OR (bk.booking_reference = 'BK-2026-PEND02' AND st.row_label = 'B' AND st.seat_number IN (1, 2))
   OR (bk.booking_reference = 'BK-2026-CANC03' AND st.row_label = 'A' AND st.seat_number = 1)
   OR (bk.booking_reference = 'BK-2026-EXP04'  AND st.row_label = 'A' AND st.seat_number = 2)
    RETURNING booking_seat_id
    ),

-- 10. PAYMENT (Successful payment for the CONFIRMED booking)
    ins_payment AS (
INSERT INTO public.payments (booking_id, transaction_reference, amount, payment_method, status, paid_at)
SELECT booking_id, 'TXN_UPI_9988776655', 800.00, 'UPI', 'SUCCESS', NOW() - INTERVAL '2 minutes'
FROM ins_bookings
WHERE booking_reference = 'BK-2026-CONF01'
    RETURNING payment_id
    )

-- 11. TICKET (Active ticket for the CONFIRMED booking)
INSERT INTO public.tickets (booking_id, status)
SELECT booking_id, 'ACTIVE'
FROM ins_bookings
WHERE booking_reference = 'BK-2026-CONF01';

COMMIT;
