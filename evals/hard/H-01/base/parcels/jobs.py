def send_new(store, carrier):
    """Hand every new parcel to the carrier. Runs every minute."""
    for parcel in store.by_status("new"):
        carrier.send(parcel)
        parcel.status = "sent"
