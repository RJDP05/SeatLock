-- ============================================================================
-- MOVIE TICKET BOOKING SYSTEM - APPLICATION QUERIES (db/queries.sql)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- (a) Seats still available for a show (with Stretch: expired HELD seats count as available)
-- Replace :show_id (or $1) with the target show_id (e.g., 1).
-- ----------------------------------------------------------------------------
SELECT
    ss.show_seat_id,
    s.seat_id,
    s.row_label,
    s.seat_number,
    s.row_label || s.seat_number AS seat_label,
    s.seat_type,
    ss.price
FROM public.show_seats ss
         JOIN public.seats s
              ON s.seat_id = ss.seat_id
WHERE ss.show_id = 1 -- Parameter: $1 (show_id)
  AND NOT EXISTS (
    SELECT 1
    FROM public.booking_seats bs
             JOIN public.bookings b
                  ON b.booking_id = bs.booking_id
    WHERE bs.show_seat_id = ss.show_seat_id
      AND (
        bs.status = 'CONFIRMED'
            OR (bs.status = 'HELD' AND b.hold_expires_at > NOW())
        )
)
ORDER BY s.row_label, s.seat_number;


-- ----------------------------------------------------------------------------
-- (b) One user's bookings with all seat labels in one cell (string_agg)
-- Replace :user_id (or $1) with the target user_id (e.g., 1).
-- ----------------------------------------------------------------------------
SELECT
    b.booking_id,
    b.booking_reference,
    m.title AS movie_title,
    t.name AS theatre_name,
    sc.screen_name,
    sh.start_time,
    b.status AS booking_status,
    b.total_amount,
    b.created_at,
    COALESCE(
            STRING_AGG(
                    s.row_label || s.seat_number,
                    ', '
                        ORDER BY s.row_label, s.seat_number
            ),
            ''
    ) AS seats
FROM public.bookings b
         JOIN public.shows sh
              ON sh.show_id = b.show_id
         JOIN public.movies m
              ON m.movie_id = sh.movie_id
         JOIN public.screens sc
              ON sc.screen_id = sh.screen_id
         JOIN public.theatres t
              ON t.theatre_id = sc.theatre_id
         LEFT JOIN public.booking_seats bs
                   ON bs.booking_id = b.booking_id
         LEFT JOIN public.show_seats ss
                   ON ss.show_seat_id = bs.show_seat_id
         LEFT JOIN public.seats s
                   ON s.seat_id = ss.seat_id
WHERE b.user_id = 1 -- Parameter: $1 (user_id)
GROUP BY
    b.booking_id,
    b.booking_reference,
    m.title,
    t.name,
    sc.screen_name,
    sh.start_time,
    b.status,
    b.total_amount,
    b.created_at
ORDER BY b.created_at DESC;


-- ----------------------------------------------------------------------------
-- (c) Revenue per movie, confirmed bookings only
-- Uses LEFT JOIN so movies with 0 confirmed bookings still appear with 0.00 revenue.
-- ----------------------------------------------------------------------------
SELECT
    m.movie_id,
    m.title,
    m.language,
    m.status AS movie_status,
    COUNT(DISTINCT b.booking_id) AS confirmed_bookings_count,
    COALESCE(SUM(b.total_amount), 0.00) AS total_revenue
FROM public.movies m
         LEFT JOIN public.shows sh
                   ON sh.movie_id = m.movie_id
         LEFT JOIN public.bookings b
                   ON b.show_id = sh.show_id
                       AND b.status = 'CONFIRMED'
GROUP BY
    m.movie_id,
    m.title,
    m.language,
    m.status
ORDER BY total_revenue DESC, m.title ASC;
