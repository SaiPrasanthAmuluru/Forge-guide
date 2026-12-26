from rooms.clock import to_local


def day_view(store, room, day):
    """Rows for the calendar page: local start, local end and title."""
    zone = room.office.zone
    rows = []
    for booking in store.for_room(room.id):
        start = to_local(booking.start, zone)
        if start.date() == day:
            rows.append((start.strftime("%H:%M"), to_local(booking.end, zone).strftime("%H:%M"), booking.title))
    return rows
