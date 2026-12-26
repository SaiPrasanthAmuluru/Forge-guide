from rooms.clock import length


def amount(booking):
    """What a booking costs."""
    return round(length(booking.start, booking.end) * booking.room.rate)


def invoice(bookings):
    lines = [(b.id, b.title, amount(b)) for b in bookings if b.status == "active"]
    return {"lines": lines, "total": sum(line[2] for line in lines)}
