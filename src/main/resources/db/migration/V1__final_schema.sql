CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE IF NOT EXISTS public.users
(
    user_id bigint NOT NULL GENERATED ALWAYS AS IDENTITY,
    full_name text NOT NULL,
    email text NOT NULL,
    phone text,
    password_hash text NOT NULL,
    role text NOT NULL DEFAULT 'USER',
    created_at timestamp(3) with time zone NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id),
    CONSTRAINT uq_users_email UNIQUE (email),
    CONSTRAINT uq_users_phone UNIQUE (phone),
    CONSTRAINT ck_users_role CHECK (role IN ('USER', 'ADMIN'))
);

CREATE TABLE IF NOT EXISTS public.movies
(
    movie_id bigint NOT NULL GENERATED ALWAYS AS IDENTITY,
    title text NOT NULL,
    description text,
    duration_minutes integer NOT NULL,
    language text NOT NULL,
    genre text,
    release_date date NOT NULL,
    rating numeric(3, 1),
    status text NOT NULL,
    PRIMARY KEY (movie_id),
    CONSTRAINT ck_duration CHECK (duration_minutes > 0),
    CONSTRAINT ck_rating CHECK (rating IS NULL OR rating BETWEEN 0 AND 10),
    CONSTRAINT ck_status CHECK (status IN ('COMING_SOON', 'NOW_SHOWING', 'INACTIVE'))
);

CREATE TABLE IF NOT EXISTS public.theatres
(
    theatre_id bigint NOT NULL GENERATED ALWAYS AS IDENTITY,
    name text NOT NULL,
    address text NOT NULL,
    city text NOT NULL,
    created_at timestamp(3) with time zone NOT NULL DEFAULT NOW(),
    PRIMARY KEY (theatre_id),
    CONSTRAINT uq_theatres_name_address_city UNIQUE (name, address, city)
);

CREATE TABLE IF NOT EXISTS public.screens
(
    screen_id bigint NOT NULL GENERATED ALWAYS AS IDENTITY,
    theatre_id bigint NOT NULL,
    screen_name text NOT NULL,
    PRIMARY KEY (screen_id),
    CONSTRAINT uq_screens_theatre_name UNIQUE (theatre_id, screen_name),
    CONSTRAINT fk_screens_theatre FOREIGN KEY (theatre_id)
        REFERENCES public.theatres (theatre_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE RESTRICT
);

CREATE TABLE IF NOT EXISTS public.seats
(
    seat_id bigint NOT NULL GENERATED ALWAYS AS IDENTITY,
    screen_id bigint NOT NULL,
    row_label text NOT NULL,
    seat_number integer NOT NULL,
    seat_type text NOT NULL DEFAULT 'REGULAR',
    PRIMARY KEY (seat_id),
    CONSTRAINT uq_seats_screen_position UNIQUE (screen_id, row_label, seat_number),
    CONSTRAINT fk_seats_screen FOREIGN KEY (screen_id)
        REFERENCES public.screens (screen_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE RESTRICT,
    CONSTRAINT ck_seats_row_label CHECK (length(trim(row_label)) > 0),
    CONSTRAINT ck_seats_seat_number CHECK (seat_number > 0),
    CONSTRAINT ck_seats_seat_type CHECK (seat_type IN ('REGULAR', 'PREMIUM', 'RECLINER'))
);

CREATE TABLE IF NOT EXISTS public.shows
(
    show_id bigint NOT NULL GENERATED ALWAYS AS IDENTITY,
    movie_id bigint NOT NULL,
    screen_id bigint NOT NULL,
    start_time timestamp(3) with time zone NOT NULL,
    end_time timestamp(3) with time zone NOT NULL,
    status text NOT NULL DEFAULT 'SCHEDULED',
    created_at timestamp(3) with time zone NOT NULL DEFAULT NOW(),
    PRIMARY KEY (show_id),
    CONSTRAINT fk_shows_movie FOREIGN KEY (movie_id)
        REFERENCES public.movies (movie_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE RESTRICT,
    CONSTRAINT fk_shows_screen FOREIGN KEY (screen_id)
        REFERENCES public.screens (screen_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE RESTRICT,
    CONSTRAINT ck_shows_valid_time CHECK (end_time > start_time),
    CONSTRAINT ck_shows_status CHECK (status IN ('SCHEDULED', 'CANCELLED')),
    CONSTRAINT excl_shows_no_overlapping EXCLUDE USING gist (
        screen_id WITH =,
        tstzrange(start_time, end_time, '[)') WITH &&)
        WHERE (status = 'SCHEDULED')
);

CREATE TABLE IF NOT EXISTS public.show_seats
(
    show_seat_id bigint NOT NULL GENERATED ALWAYS AS IDENTITY,
    show_id bigint NOT NULL,
    seat_id bigint NOT NULL,
    price numeric(10, 2) NOT NULL,
    PRIMARY KEY (show_seat_id),
    CONSTRAINT uq_show_seats_show_seat UNIQUE (show_id, seat_id),
    CONSTRAINT uq_show_seats_id_show UNIQUE (show_seat_id, show_id),
    CONSTRAINT fk_show_seats_show FOREIGN KEY (show_id)
        REFERENCES public.shows (show_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE RESTRICT,
    CONSTRAINT fk_show_seats_seat FOREIGN KEY (seat_id)
        REFERENCES public.seats (seat_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE RESTRICT,
    CONSTRAINT ck_show_seats_price CHECK (price >= 0)
);

CREATE TABLE IF NOT EXISTS public.bookings
(
    booking_id bigint NOT NULL GENERATED ALWAYS AS IDENTITY,
    user_id bigint NOT NULL,
    show_id bigint NOT NULL,
    booking_reference text NOT NULL,
    total_amount numeric(10, 2) NOT NULL,
    status text NOT NULL DEFAULT 'PENDING',
    created_at timestamp(3) with time zone NOT NULL DEFAULT now(),
    hold_expires_at timestamp(3) with time zone,
    confirmed_at timestamp(3) with time zone,
    PRIMARY KEY (booking_id),
    CONSTRAINT uq_bookings_reference UNIQUE (booking_reference),
    CONSTRAINT uq_bookings_id_show UNIQUE (booking_id, show_id),
    CONSTRAINT fk_bookings_user FOREIGN KEY (user_id)
        REFERENCES public.users (user_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE RESTRICT,
    CONSTRAINT fk_bookings_show FOREIGN KEY (show_id)
        REFERENCES public.shows (show_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE RESTRICT,
    CONSTRAINT ck_bookings_total_amount CHECK (total_amount >= 0),
    CONSTRAINT ck_bookings_status CHECK (status IN ('PENDING', 'CONFIRMED', 'CANCELLED', 'FAILED', 'EXPIRED')),
    CONSTRAINT ck_pending_has_hold CHECK (status <> 'PENDING' OR hold_expires_at IS NOT NULL),
    CONSTRAINT ck_confirmed_has_timestamp CHECK (status <> 'CONFIRMED' OR confirmed_at IS NOT NULL)
);

CREATE TABLE IF NOT EXISTS public.booking_seats
(
    booking_seat_id bigint NOT NULL GENERATED ALWAYS AS IDENTITY,
    booking_id bigint NOT NULL,
    show_seat_id bigint NOT NULL,
    show_id bigint NOT NULL,
    price numeric(10, 2) NOT NULL,
    status text NOT NULL DEFAULT 'HELD',
    PRIMARY KEY (booking_seat_id),
    CONSTRAINT uq_booking_seats_booking_showseat UNIQUE (booking_id, show_seat_id),
    CONSTRAINT fk_booking_seats_booking_show FOREIGN KEY (booking_id, show_id)
        REFERENCES public.bookings (booking_id, show_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE RESTRICT,
    CONSTRAINT fk_booking_seats_inventory_show FOREIGN KEY (show_seat_id, show_id)
        REFERENCES public.show_seats (show_seat_id, show_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE RESTRICT,
    CONSTRAINT ck_booking_seats_price CHECK (price >= 0),
    CONSTRAINT ck_booking_seats_status CHECK (status IN ('HELD', 'CONFIRMED', 'RELEASED'))
);

CREATE TABLE IF NOT EXISTS public.payments
(
    payment_id bigint NOT NULL GENERATED ALWAYS AS IDENTITY,
    booking_id bigint NOT NULL,
    transaction_reference text,
    amount numeric(10, 2) NOT NULL,
    payment_method text,
    status text NOT NULL DEFAULT 'PENDING',
    created_at timestamp(3) with time zone NOT NULL DEFAULT NOW(),
    paid_at timestamp(3) with time zone,
    PRIMARY KEY (payment_id),
    CONSTRAINT uq_payments_transaction_ref UNIQUE (transaction_reference),
    CONSTRAINT fk_payments_booking FOREIGN KEY (booking_id)
        REFERENCES public.bookings (booking_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE RESTRICT,
    CONSTRAINT ck_payments_amount CHECK (amount >= 0),
    CONSTRAINT ck_payments_status CHECK (status IN ('PENDING', 'SUCCESS', 'FAILED', 'REFUND_PENDING', 'REFUNDED')),
    CONSTRAINT ck_payments_paid_at CHECK (status NOT IN ('SUCCESS', 'REFUND_PENDING', 'REFUNDED') OR paid_at IS NOT NULL)
);

CREATE TABLE IF NOT EXISTS public.tickets
(
    ticket_id bigint NOT NULL GENERATED ALWAYS AS IDENTITY,
    booking_id bigint NOT NULL,
    ticket_code uuid NOT NULL DEFAULT gen_random_uuid(),
    issued_at timestamp(3) with time zone NOT NULL DEFAULT NOW(),
    used_at timestamp(3) with time zone,
    status text NOT NULL DEFAULT 'ACTIVE',
    PRIMARY KEY (ticket_id),
    CONSTRAINT uq_tickets_booking UNIQUE (booking_id),
    CONSTRAINT uq_tickets_code UNIQUE (ticket_code),
    CONSTRAINT fk_tickets_booking FOREIGN KEY (booking_id)
        REFERENCES public.bookings (booking_id) MATCH SIMPLE
        ON UPDATE NO ACTION
        ON DELETE RESTRICT,
    CONSTRAINT ck_tickets_status CHECK (status IN ('ACTIVE', 'CANCELLED', 'USED')),
    CONSTRAINT ck_tickets_used_at CHECK (status <> 'USED' OR used_at IS NOT NULL)
);



--- Indexing ---
CREATE INDEX IF NOT EXISTS idx_theatres_city_lower
    ON public.theatres (LOWER(city));

CREATE INDEX IF NOT EXISTS idx_movies_status_release
    ON public.movies (status, release_date DESC);

CREATE INDEX IF NOT EXISTS idx_shows_movie_start
    ON public.shows (movie_id, start_time)
    WHERE (status = 'SCHEDULED');

CREATE INDEX IF NOT EXISTS idx_shows_screen_start
    ON public.shows (screen_id, start_time);

CREATE INDEX IF NOT EXISTS idx_bookings_user_created
    ON public.bookings (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_bookings_show
    ON public.bookings (show_id);

CREATE INDEX IF NOT EXISTS idx_bookings_pending_expiry
    ON public.bookings (hold_expires_at)
    WHERE (status = 'PENDING');

CREATE INDEX IF NOT EXISTS idx_payments_booking
    ON public.payments (booking_id);

CREATE UNIQUE INDEX IF NOT EXISTS uq_booking_seats_active_seat
    ON public.booking_seats (show_seat_id)
    WHERE (status IN ('HELD', 'CONFIRMED'));

CREATE UNIQUE INDEX IF NOT EXISTS uq_payments_one_success_per_booking
    ON public.payments (booking_id)
    WHERE (status IN ('SUCCESS', 'REFUND_PENDING', 'REFUNDED'));