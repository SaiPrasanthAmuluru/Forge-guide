from rooms.access import check_editor
from rooms.models import Booking


class Taken(Exception):
    pass


def check_free(store, room, start, end):
    if start >= end:
        raise ValueError("a booking must end after it starts")
    for other in store.by_room(room.id):
        if other.start < end and start < other.end:
            raise Taken(f"{room.name} is taken by booking {other.id}")


def create(store, user, room, start, end, title=""):
    check_free(store, room, start, end)
    return store.add(Booking(0, room, user, start, end, title))


def cancel(store, user, id):
    booking = store.get(id)
    check_editor(user, booking)
    booking.status = "cancelled"
    return booking
