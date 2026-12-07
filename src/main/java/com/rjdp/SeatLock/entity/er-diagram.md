# Movie Ticket Booking System — Entity-Relationship Diagram

```mermaid
erDiagram
    USERS {
        bigint user_id PK
        text full_name
        text email UK
        text phone UK
        text password_hash
        text role
        timestamptz created_at
    }

    MOVIES {
        bigint movie_id PK
        text title
        text description
        int duration_minutes
        text language
        text genre
        date release_date
        numeric rating
        text status
    }

    THEATRES {
        bigint theatre_id PK
        text name
        text address
        text city
        timestamptz created_at
    }

    SCREENS {
        bigint screen_id PK
        bigint theatre_id FK
        text screen_name
    }

    SEATS {
        bigint seat_id PK
        bigint screen_id FK
        text row_label
        int seat_number
        text seat_type
    }

    SHOWS {
        bigint show_id PK
        bigint movie_id FK
        bigint screen_id FK
        timestamptz start_time
        timestamptz end_time
        text status
        timestamptz created_at
    }

    SHOW_SEATS {
        bigint show_seat_id PK
        bigint show_id FK
        bigint seat_id FK
        numeric price
    }

    BOOKINGS {
        bigint booking_id PK
        bigint user_id FK
        bigint show_id FK
        text booking_reference UK
        numeric total_amount
        text status
        timestamptz created_at
        timestamptz hold_expires_at
        timestamptz confirmed_at
    }

    BOOKING_SEATS {
        bigint booking_seat_id PK
        bigint booking_id FK
        bigint show_seat_id FK
        bigint show_id FK
        numeric price
        text status
    }

    PAYMENTS {
        bigint payment_id PK
        bigint booking_id FK
        text transaction_reference UK
        numeric amount
        text payment_method
        text status
        timestamptz created_at
        timestamptz paid_at
    }

    TICKETS {
        bigint ticket_id PK
        bigint booking_id PK, FK
        uuid ticket_code UK
        timestamptz issued_at
        timestamptz used_at
        text status
    }

    %% Venue & Layout Hierarchy
    THEATRES ||--o{ SCREENS : "has"
    SCREENS ||--o{ SEATS : "contains"

    %% Scheduling & Seat Inventory
    MOVIES ||--o{ SHOWS : "screened in"
    SCREENS ||--o{ SHOWS : "hosts"
    SHOWS ||--o{ SHOW_SEATS : "generates inventory"
    SEATS ||--o{ SHOW_SEATS : "priced per show"

    %% Booking & Seat Allocation
    USERS ||--o{ BOOKINGS : "places"
    SHOWS ||--o{ BOOKINGS : "booked for"
    BOOKINGS ||--o{ BOOKING_SEATS : "reserves (booking_id, show_id)"
    SHOW_SEATS ||--o{ BOOKING_SEATS : "allocated via (show_seat_id, show_id)"

    %% Fulfillment (Payment & Ticket)
    BOOKINGS ||--o{ PAYMENTS : "paid via"
    BOOKINGS ||--o| TICKETS : "issues (1-to-1)"
```

## Key Architectural Highlights
* **Composite Foreign Keys in `booking_seats`:** Both `(booking_id, show_id)` and `(show_seat_id, show_id)` enforce at the database level that a booking can never attach a seat from a different show.
* **1-to-1 Ticket Issuance:** `tickets.booking_id` has a `UNIQUE` constraint (`uq_tickets_booking`), restricting each confirmed booking to at most one issued ticket.
* **Concurrency & Integrity Guards:** Partial unique indexes (`uq_booking_seats_active_seat` and `uq_payments_one_success_per_booking`) and a GiST exclusion constraint (`excl_shows_no_overlapping`) prevent double-booked seats, duplicate successful payments, and overlapping showtimes.
