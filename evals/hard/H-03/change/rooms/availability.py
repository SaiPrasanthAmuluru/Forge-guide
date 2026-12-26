"""Free times of a room, kept in memory because the search page asks for them on every key press."""
from datetime import datetime, time, timedelta

from rooms.clock import local_day, to_utc

OPENS = time(8)
CLOSES = time(20)


class Availability:
    def __init__(self, store):
        self._store = store
        self._days = {}

    def free(self, room, day):
        """List of (start, end) in UTC that nobody has booked on a local day."""
        key = (room.id, day)
        if key not in self._days:
            self._days[key] = self._find(room, day)
        return list(self._days[key])

    def forget(self, room, start, end):
        """Call this after a booking of the room was added, removed or changed."""
        day = local_day(start, room.office.zone)
        last = local_day(end, room.office.zone)
        while day <= last:
            self._days.pop((room.id, day), None)
            day += timedelta(days=1)

    def _find(self, room, day):
        zone = room.office.zone
        free_from = to_utc(datetime.combine(day, OPENS), zone)
        closes = to_utc(datetime.combine(day, CLOSES), zone)
        gaps = []
        for booking in self._store.for_room(room.id):
            if booking.end <= free_from or booking.start >= closes:
                continue
            if booking.start > free_from:
                gaps.append((free_from, booking.start))
            free_from = max(free_from, booking.end)
        if free_from < closes:
            gaps.append((free_from, closes))
        return gaps
