from datetime import datetime, timezone

from rooms.models import Office, Room, User

BERLIN = Office(1, "Berlin", "Europe/Berlin")
LISBON = Office(2, "Lisbon", "Europe/Lisbon")
BLUE = Room(1, BERLIN, "Blue", 6, 20)
GREEN = Room(2, LISBON, "Green", 10, 30)
ANN = User(1, "Ann", 1)
BO = User(2, "Bo", 1)
MIA = User(3, "Mia", 1, manager=True)


def at(day, hour, minute=0, month=5):
    return datetime(2026, month, day, hour, minute, tzinfo=timezone.utc)
