"""Puts the parts together."""
from rooms.availability import Availability
from rooms.bookings import Bookings
from rooms.notices import Notices
from rooms.payments import Payments
from rooms.store import Store
from rooms.waitlist import Waitlist


class App:
    def __init__(self, send, payment_service):
        self.store = Store()
        self.availability = Availability(self.store)
        self.waitlist = Waitlist(self.store)
        self.notices = Notices(send)
        self.bookings = Bookings(self.store, self.availability, self.waitlist, self.notices)
        self.payments = Payments(payment_service)
