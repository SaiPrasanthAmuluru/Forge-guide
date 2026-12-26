from dataclasses import dataclass, field
from datetime import datetime


@dataclass
class Office:
    id: int
    name: str
    zone: str


@dataclass
class Room:
    id: int
    office: Office
    name: str
    seats: int
    rate: int


@dataclass
class User:
    id: int
    name: str
    office_id: int
    manager: bool = False


@dataclass
class Booking:
    id: int
    room: Room
    owner: User
    start: datetime
    end: datetime
    title: str = ""
    status: str = "active"
    guests: list = field(default_factory=list)
