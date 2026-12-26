"""Messages to the owner and the guests of a booking."""
import logging

from rooms.clock import length, spoken, to_local

log = logging.getLogger(__name__)


class Notices:
    def __init__(self, send):
        self._send = send

    def booked(self, booking):
        self._tell(booking, "Booked")

    def moved(self, booking):
        self._tell(booking, "Moved")

    def cancelled(self, booking):
        self._tell(booking, "Cancelled")

    def _tell(self, booking, word):
        text = f"{word}: {describe(booking)}"
        for person in [booking.owner.id, *booking.guests]:
            try:
                self._send(person, text)
            except Exception:  # a message is a courtesy, the booking itself must not fail because of it
                log.warning("message to %s failed", person, exc_info=True)


def describe(booking):
    start = to_local(booking.start, booking.room.office.zone)
    took = spoken(length(booking.start, booking.end))
    title = booking.title or "Meeting"
    return f"{title} in {booking.room.name}, {start:%d.%m.%Y %H:%M}, {took}"
