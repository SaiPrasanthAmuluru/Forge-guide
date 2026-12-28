"""How much the rooms are used."""
from collections import defaultdict

from rooms.clock import length


def minutes_by_room(bookings):
    used = defaultdict(int)
    for b in bookings:
        if b.status == "active":
            used[b.room.id] += length(b.start, b.end)
    return dict(used)


def busiest(bookings, count=3):
    """Ids of the rooms with the most booked time, the busiest one first."""
    used = minutes_by_room(bookings)
    return sorted(used, key=lambda id: (-used[id], id))[:count]
