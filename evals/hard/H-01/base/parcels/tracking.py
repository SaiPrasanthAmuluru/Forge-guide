from parcels.api import owned


def track(user, store, text):
    """Status text for the tracking page."""
    try:
        return owned(user, store, text).status
    except ValueError:
        return "Please check the parcel number"
