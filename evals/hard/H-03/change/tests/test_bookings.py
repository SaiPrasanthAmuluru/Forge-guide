import unittest
from datetime import date

from rooms.app import App
from rooms.calendar import day_view
from rooms.rules import NotAllowed, Taken
from rooms.waitlist import Wait
from tests.helpers import ANN, BLUE, BO, MIA, at

NOW = at(1, 8)


def app():
    sent = []
    made = App(lambda person, text: sent.append((person, text)), None)
    made.sent = sent
    return made


class Bookings(unittest.TestCase):
    def test_overlap_is_refused(self):
        a = app()
        a.bookings.create(ANN, BLUE, at(4, 8), at(4, 9))
        with self.assertRaises(Taken):
            a.bookings.create(BO, BLUE, at(4, 8, 30), at(4, 9, 30))
        a.bookings.create(BO, BLUE, at(4, 9), at(4, 10))

    def test_who_may_cancel(self):
        a = app()
        booking = a.bookings.create(ANN, BLUE, at(4, 8), at(4, 9))
        with self.assertRaises(NotAllowed):
            a.bookings.cancel(BO, booking.id, NOW)
        self.assertEqual(a.bookings.cancel(MIA, booking.id, NOW).status, "cancelled")

    def test_day_view_is_local(self):
        a = app()
        a.bookings.create(ANN, BLUE, at(4, 8), at(4, 9), "Plan")
        self.assertEqual(day_view(a.store, BLUE, date(2026, 5, 4)), [("10:00", "11:00", "Plan")])

    def test_move_within_its_own_time(self):
        a = app()
        booking = a.bookings.create(ANN, BLUE, at(4, 8), at(4, 10))
        a.bookings.move(ANN, booking.id, BLUE, at(4, 9), at(4, 11), NOW)
        self.assertEqual(booking.start, at(4, 9))

    def test_too_many_guests(self):
        with self.assertRaises(ValueError):
            app().bookings.create(ANN, BLUE, at(4, 8), at(4, 9), guests=[11, 12, 13, 14, 15, 16])

    def test_first_in_line_gets_the_room(self):
        a = app()
        booking = a.bookings.create(ANN, BLUE, at(4, 8), at(4, 9))
        a.waitlist.add(Wait(BO, BLUE, at(4, 8), at(4, 9), at(3, 8)))
        a.waitlist.add(Wait(MIA, BLUE, at(4, 8), at(4, 9), at(3, 8)))
        a.bookings.cancel(ANN, booking.id, NOW)
        self.assertEqual([b.owner for b in a.store.for_room(BLUE.id)], [BO])
        self.assertEqual([w.user for w in a.waitlist.waiting(BLUE)], [MIA])
