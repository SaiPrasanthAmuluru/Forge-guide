from datetime import timezone
from zoneinfo import ZoneInfo


def length(start, end):
    """Time between start and end, in whole minutes."""
    return int((end - start).total_seconds() // 60)


def to_local(moment, zone):
    return moment.astimezone(ZoneInfo(zone))


def to_utc(moment, zone):
    """UTC time of a local time without a zone."""
    return moment.replace(tzinfo=ZoneInfo(zone)).astimezone(timezone.utc)


def local_day(moment, zone):
    return to_local(moment, zone).date()


def spoken(minutes):
    """Text such as "1 h 30 min" for a number of minutes."""
    hours, rest = divmod(minutes, 60)
    parts = []
    if hours:
        parts.append(f"{hours} h")
    if rest or not hours:
        parts.append(f"{rest} min")
    return " ".join(parts)
