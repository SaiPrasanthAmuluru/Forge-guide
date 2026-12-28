import unittest

from rooms.app import App
from rooms.recurring import create_series, weekly
from tests.helpers import ANN, BLUE, BO, at


class Recurring(unittest.TestCase):
    def test_weekly(self):
        self.assertEqual([s for s, _ in weekly(at(4, 8), at(4, 9), 3)], [at(4, 8), at(11, 8), at(18, 8)])

    def test_taken_weeks_are_reported(self):
        app = App(lambda person, text: None, None)
        app.bookings.create(BO, BLUE, at(11, 8), at(11, 9))
        made, taken = create_series(app.bookings, ANN, BLUE, at(4, 8), at(4, 9), 3)
        self.assertEqual(len(made), 2)
        self.assertEqual(taken, [at(11, 8)])
