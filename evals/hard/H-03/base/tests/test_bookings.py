import unittest
from datetime import date

from rooms.access import NotAllowed
from rooms.bookings import Taken, cancel, create
from rooms.calendar import day_view
from rooms.store import Store
from tests.helpers import ANN, BLUE, BO, MIA, at


class Bookings(unittest.TestCase):
    def test_overlap_is_refused(self):
        store = Store()
        create(store, ANN, BLUE, at(4, 8), at(4, 9))
        with self.assertRaises(Taken):
            create(store, BO, BLUE, at(4, 8, 30), at(4, 9, 30))
        create(store, BO, BLUE, at(4, 9), at(4, 10))

    def test_who_may_cancel(self):
        store = Store()
        booking = create(store, ANN, BLUE, at(4, 8), at(4, 9))
        with self.assertRaises(NotAllowed):
            cancel(store, BO, booking.id)
        self.assertEqual(cancel(store, MIA, booking.id).status, "cancelled")

    def test_day_view_is_local(self):
        store = Store()
        create(store, ANN, BLUE, at(4, 8), at(4, 9), "Plan")
        self.assertEqual(day_view(store, BLUE, date(2026, 5, 4)), [("10:00", "11:00", "Plan")])
