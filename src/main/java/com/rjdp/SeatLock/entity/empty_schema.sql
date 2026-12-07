-- DELETE ALL DATA FROM ALL TABLES
TRUNCATE TABLE
    public.tickets,
    public.payments,
    public.booking_seats,
    public.bookings,
    public.show_seats,
    public.shows,
    public.seats,
    public.screens,
    public.theatres,
    public.movies,
    public.users
RESTART IDENTITY CASCADE;
