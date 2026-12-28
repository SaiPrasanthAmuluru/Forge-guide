from datetime import datetime, timezone

from feed.client import Client
from feed.view import titles


def test_entry():
    client = Client(lambda path: {"title": "One", "date": "2026-01-02T03:04:05+00:00"})
    row = client.entry("a", 1)
    assert row["date"] == datetime(2026, 1, 2, 3, 4, 5, tzinfo=timezone.utc)


def test_titles_newest_first():
    items = [{"title": "old", "date": "2026-01-01"}, {"title": "new", "date": "2026-01-02"}]
    client = Client(lambda path: {"items": items, "pages": 1})
    assert titles(client, "a") == ["new", "old"]
