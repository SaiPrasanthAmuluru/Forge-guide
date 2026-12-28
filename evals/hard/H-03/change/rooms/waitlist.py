from dataclasses import dataclass
from datetime import datetime

from rooms.models import Room, User
from rooms.rules import Taken, check_free


@dataclass
class Wait:
    user: User
    room: Room
    start: datetime
    end: datetime
    deadline: datetime
    title: str = ""


class Waitlist:
    def __init__(self, store):
        self._store = store
        self._waits = {}

    def add(self, wait):
        self._waits.setdefault(wait.room.id, []).append(wait)

    def waiting(self, room):
        return list(self._waits.get(room.id, []))

    def ready(self, room, now):
        """Take out and yield each wait whose time is free, in the order people joined."""
        self._drop_late(room, now)
        for wait in self.waiting(room):
            try:
                check_free(self._store, room, wait.start, wait.end)
            except Taken:
                continue
            self._waits[room.id].remove(wait)
            yield wait

    def _drop_late(self, room, now):
        waits = self._waits.get(room.id, [])
        for wait in waits:
            if wait.deadline < now:
                waits.remove(wait)
