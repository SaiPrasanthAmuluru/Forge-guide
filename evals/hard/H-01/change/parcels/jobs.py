import logging

log = logging.getLogger(__name__)


def send_new(store, carrier, metrics=None):
    """Hand every new parcel to the carrier. Runs every minute."""
    for parcel in store.by_status("new"):
        parcel.status = "sent"
        try:
            carrier.send(parcel)
        except ConnectionError:
            log.warning("carrier not reachable for parcel %s", parcel.id)
            continue
        if metrics is not None:
            try:
                metrics.count("sent")
            except Exception:  # counting is best effort, sending must go on
                log.debug("metrics not reachable", exc_info=True)
