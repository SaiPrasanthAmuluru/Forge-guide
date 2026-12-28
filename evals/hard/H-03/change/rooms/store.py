class Store:
    def __init__(self):
        self._rows = {}
        self._next = 1

    def add(self, booking):
        booking.id = self._next
        self._next += 1
        self._rows[booking.id] = booking
        return booking

    def get(self, id):
        return self._rows[id]

    def for_room(self, room_id):
        """Active bookings of a room, first one first."""
        rows = [b for b in self._rows.values() if b.room.id == room_id and b.status == "active"]
        return sorted(rows, key=lambda b: b.start)

    def all(self):
        return list(self._rows.values())
