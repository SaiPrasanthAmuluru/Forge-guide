import unittest
from datetime import date

from rooms.app import App
from rooms.export import to_csv
from rooms.search import find
from rooms.stats import busiest, minutes_by_room
from tests.helpers import ANN, BLUE, BO, GREEN, at


class Lists(unittest.TestCase):
    def setUp(self):
        self.app = App(lambda person, text: None, None)
        self.app.bookings.create(ANN, BLUE, at(4, 8), at(4, 9), "Plan")
        self.app.bookings.create(BO, BLUE, at(4, 10), at(4, 12), "Review")
        self.app.bookings.create(BO, GREEN, at(5, 8), at(5, 9), "Plan again")

    def test_pages(self):
        first = find(self.app.store, size=2)
        self.assertEqual([b.title for b in first.rows], ["Plan", "Review"])
        second = find(self.app.store, after=first.after, size=2)
        self.assertEqual([b.title for b in second.rows], ["Plan again"])
        self.assertIsNone(second.after)

    def test_text(self):
        self.assertEqual(len(find(self.app.store, " plan ").rows), 2)

    def test_free_times(self):
        free = self.app.availability.free(BLUE, date(2026, 5, 4))
        self.assertEqual(free, [(at(4, 6), at(4, 8)), (at(4, 9), at(4, 10)), (at(4, 12), at(4, 18))])

    def test_stats(self):
        rows = self.app.store.all()
        self.assertEqual(minutes_by_room(rows), {BLUE.id: 180, GREEN.id: 60})
        self.assertEqual(busiest(rows), [BLUE.id, GREEN.id])

    def test_csv_has_one_line_per_booking(self):
        self.assertEqual(len(to_csv(self.app.store.all()).splitlines()), 4)
