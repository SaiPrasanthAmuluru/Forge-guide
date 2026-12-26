from datetime import datetime, timezone


def parse_date(text):
    value = datetime.strptime(text[:19], "%Y-%m-%dT%H:%M:%S") if "T" in text else datetime.fromisoformat(text)
    return value.replace(tzinfo=timezone.utc)
