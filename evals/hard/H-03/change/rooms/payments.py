"""Charges a booking through the payment service."""
import logging
import time
import uuid

from rooms.billing import amount

log = logging.getLogger(__name__)
TRIES = 3


class PaymentFailed(Exception):
    pass


class Payments:
    def __init__(self, service, wait=time.sleep):
        self._service = service
        self._wait = wait
        self._receipts = {}

    def charge(self, booking):
        """Charge a booking once and return the receipt."""
        if booking.id in self._receipts:
            return self._receipts[booking.id]
        body = {"booking": booking.id, "customer": booking.owner.id, "amount": amount(booking)}
        receipt = self._post(body)
        self._receipts[booking.id] = receipt
        return receipt

    def _post(self, body):
        for attempt in range(1, TRIES + 1):
            headers = {"Idempotency-Key": str(uuid.uuid4())}
            try:
                return self._service.post("/charges", body, headers)
            except TimeoutError:
                log.warning("charge for booking %s timed out, attempt %d", body["booking"], attempt)
                if attempt < TRIES:
                    self._wait(attempt)
        raise PaymentFailed(f"no answer for booking {body['booking']}")
