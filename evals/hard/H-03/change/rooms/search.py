"""The booking list, page by page."""
from dataclasses import dataclass
from datetime import datetime
from typing import Optional

PAGE = 20


@dataclass
class Page:
    rows: list
    after: Optional[datetime]


def matches(booking, text):
    text = text.strip().lower()
    return not text or text in booking.title.lower() or text in booking.room.name.lower()


def find(store, text="", after=None, size=PAGE):
    """Active bookings by start time. Pass the `after` of one page to get the next; None means the end."""
    rows = [b for b in store.all() if b.status == "active" and matches(b, text)]
    rows.sort(key=lambda b: (b.start, b.id))
    if after is not None:
        rows = [b for b in rows if b.start > after]
    page = rows[:size]
    more = len(rows) > size
    return Page(page, page[-1].start if more else None)
