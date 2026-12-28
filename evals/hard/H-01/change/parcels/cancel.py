from parcels.api import owned
from parcels.ids import parse_id


def cancel(user, store, text):
    parcel = owned(user, store, text)
    if parcel.status != "new":
        raise ValueError("already sent")
    parcel.status = "cancelled"
    return parcel


def cancel_many(user, store, texts):
    """Cancel a list of parcels and return the ids that were cancelled."""
    done = []
    for text in texts:
        id = parse_id(text)
        if id is None:
            continue
        parcel = store.get(id)
        if parcel.status == "new":
            parcel.status = "cancelled"
            done.append(text)
    return done
