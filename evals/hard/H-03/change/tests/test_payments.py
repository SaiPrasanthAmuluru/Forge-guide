import unittest

from rooms.models import Booking
from rooms.payments import PaymentFailed, Payments
from tests.helpers import ANN, BLUE, at


class Service:
    def __init__(self, failures):
        self.failures = failures
        self.calls = 0

    def post(self, path, body, headers):
        self.calls += 1
        if self.calls <= self.failures:
            raise TimeoutError()
        return {"receipt": self.calls}


class PaymentTests(unittest.TestCase):
    def setUp(self):
        self.booking = Booking(1, BLUE, ANN, at(4, 8), at(4, 9))

    def test_tries_again_after_a_timeout(self):
        service = Service(1)
        payments = Payments(service, wait=lambda seconds: None)
        self.assertEqual(payments.charge(self.booking), {"receipt": 2})
        payments.charge(self.booking)
        self.assertEqual(service.calls, 2)

    def test_gives_up(self):
        with self.assertRaises(PaymentFailed):
            Payments(Service(9), wait=lambda seconds: None).charge(self.booking)
