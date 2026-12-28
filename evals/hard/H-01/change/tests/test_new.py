from parcels.cancel import cancel, cancel_many
from parcels.export import to_csv
from parcels.models import Parcel
from parcels.pricing import price
from parcels.store import Store


class User:
    def __init__(self, id):
        self.id = id


def test_price():
    assert [price(w) for w in (1, 10, 30)] == [4, 9, 15]


def test_cancel():
    store = Store()
    store.add(Parcel(1, 7, "Ann", 2))
    store.add(Parcel(2, 7, "Bo", 2))
    assert cancel(User(7), store, "P-1").status == "cancelled"
    assert cancel_many(User(7), store, ["P-1", "P-2", "x"]) == ["P-2"]


def test_csv():
    assert to_csv([Parcel(1, 7, "Ann", 2)]) == "id,receiver,weight,price\n1,Ann,2,4\n"
