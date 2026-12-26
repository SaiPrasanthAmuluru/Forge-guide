"""Weekly bookings."""
from datetime import timedelta

from rooms.rules import Taken

MOST = 52


def weekly(start, end, times):
    """Start and end of each booking in a weekly series, the first one included."""
    if not 1 <= times <= MOST:
        raise ValueError(f"a series has 1 to {MOST} bookings")
    step = timedelta(weeks=1)
    return [(start + step * n, end + step * n) for n in range(times)]


def create_series(bookings, user, room, start, end, times, title=""):
    """Book every week that is free. Returns the bookings and the starts that were taken."""
    made, taken = [], []
    for first, last in weekly(start, end, times):
        try:
            made.append(bookings.create(user, room, first, last, title))
        except Taken:
            taken.append(first)
    return made, taken
