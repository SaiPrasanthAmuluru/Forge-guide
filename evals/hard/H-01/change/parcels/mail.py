def tell(outbox, parcel, text, told=set()):
    """Write to the owner, once per parcel in a run."""
    if parcel.id in told:
        return
    told.add(parcel.id)
    outbox.append((parcel.owner_id, text))
