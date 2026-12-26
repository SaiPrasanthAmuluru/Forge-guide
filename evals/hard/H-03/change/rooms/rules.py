"""Who may do what, and when a room can be booked."""
from datetime import timedelta

LONGEST = timedelta(hours=12)


class NotAllowed(Exception):
    pass


class Taken(Exception):
    pass


def check_editor(user, booking):
    if user.manager or booking.owner.id == user.id:
        return
    raise NotAllowed(f"{user.name} may not edit booking {booking.id}")


def check_times(start, end):
    if start >= end:
        raise ValueError("a booking must end after it starts")
    if end - start > LONGEST:
        raise ValueError("a booking may last 12 hours at most")


def check_seats(room, guests):
    # The owner needs a seat too.
    if len(guests) + 1 > room.seats:
        raise ValueError(f"{room.name} has only {room.seats} seats")


def check_free(store, room, start, end, ignore=None):
    """Raise Taken when another booking overlaps. A booking that is being moved ignores itself."""
    for other in store.for_room(room.id):
        if other.id != ignore and other.start < end and start < other.end:
            raise Taken(f"{room.name} is taken by booking {other.id}")
