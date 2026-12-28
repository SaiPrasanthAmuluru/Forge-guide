def tell(outbox, parcel, text):
    outbox.append((parcel.owner_id, text))
