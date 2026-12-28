"""CSV file of bookings for the finance team."""
import csv
import io

from rooms.billing import amount
from rooms.clock import to_local

HEAD = ["id", "office", "room", "owner", "start", "end", "amount"]


def plain(text):
    """Keep a spreadsheet from reading a name as a formula."""
    return "'" + text if text[:1] in ("=", "+", "-", "@") else text


def to_csv(bookings):
    out = io.StringIO()
    writer = csv.writer(out, lineterminator="\n")
    writer.writerow(HEAD)
    for b in bookings:
        if b.status != "active":
            continue
        zone = b.room.office.zone
        writer.writerow([
            b.id,
            plain(b.room.office.name),
            plain(b.room.name),
            plain(b.owner.name),
            to_local(b.start, zone).isoformat(timespec="minutes"),
            to_local(b.end, zone).isoformat(timespec="minutes"),
            amount(b),
        ])
    return out.getvalue()
