import pytest

from parcels.api import NotAllowed, owned
from parcels.ids import parse_id
from parcels.jobs import send_new
from parcels.models import Parcel
from parcels.store import Store


class User:
    def __init__(self, id):
        self.id = id


def test_only_the_owner_gets_a_parcel():
    store = Store()
    store.add(Parcel(1, 7, "Ann", 2))
    assert owned(User(7), store, "P-1").receiver == "Ann"
    with pytest.raises(NotAllowed):
        owned(User(8), store, "P-1")


def test_parse_id():
    assert parse_id("P-12") == 12


def test_send_new():
    class Carrier:
        sent = []

        def send(self, parcel):
            self.sent.append(parcel.id)

    store = Store()
    store.add(Parcel(1, 7, "Ann", 2))
    send_new(store, Carrier())
    assert Carrier.sent == [1]
