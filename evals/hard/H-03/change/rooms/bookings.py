from rooms.models import Booking
from rooms.rules import check_editor, check_free, check_seats, check_times


class Bookings:
    """Every change to a booking goes through this class."""

    def __init__(self, store, availability, waitlist, notices):
        self._store = store
        self._availability = availability
        self._waitlist = waitlist
        self._notices = notices

    def create(self, user, room, start, end, title="", guests=()):
        check_times(start, end)
        check_seats(room, guests)
        check_free(self._store, room, start, end)
        booking = self._store.add(Booking(0, room, user, start, end, title, guests=list(guests)))
        self._availability.forget(room, start, end)
        self._notices.booked(booking)
        return booking

    def cancel(self, user, id, now):
        booking = self._store.get(id)
        check_editor(user, booking)
        if booking.status == "cancelled":
            return booking
        booking.status = "cancelled"
        self._availability.forget(booking.room, booking.start, booking.end)
        self._notices.cancelled(booking)
        self._offer(booking.room, now)
        return booking

    def move(self, user, id, room, start, end, now):
        """Give a booking another time, another room or both."""
        booking = self._store.get(id)
        check_editor(user, booking)
        if booking.status != "active":
            raise ValueError("only an active booking can be moved")
        check_times(start, end)
        check_seats(room, booking.guests)
        check_free(self._store, room, start, end, ignore=booking.id)
        old_room = booking.room
        booking.room, booking.start, booking.end = room, start, end
        self._availability.forget(old_room, booking.start, booking.end)
        self._availability.forget(room, start, end)
        self._notices.moved(booking)
        self._offer(old_room, now)
        return booking

    def _offer(self, room, now):
        """Book the room for people who were waiting for a time that is free now."""
        for wait in self._waitlist.ready(room, now):
            self.create(wait.user, room, wait.start, wait.end, wait.title)
