from datetime import timezone
from zoneinfo import ZoneInfo


def length(start, end):
    """Time between start and end, in hours."""
    return (end - start).total_seconds() / 3600


def to_local(moment, zone):
    return moment.astimezone(ZoneInfo(zone))


def to_utc(moment, zone):
    """UTC time of a local time without a zone."""
    return moment.replace(tzinfo=ZoneInfo(zone)).astimezone(timezone.utc)
