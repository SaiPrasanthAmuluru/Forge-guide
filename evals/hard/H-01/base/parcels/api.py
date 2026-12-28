from parcels.ids import parse_id


class NotAllowed(Exception):
    pass


def owned(user, store, text):
    parcel = store.get(parse_id(text))
    if parcel.owner_id != user.id:
        raise NotAllowed(text)
    return parcel
