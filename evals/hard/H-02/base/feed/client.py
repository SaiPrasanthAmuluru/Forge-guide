import time
from datetime import datetime, timezone


class Client:
    """fetch(path) returns the decoded body, or raises OSError when the server cannot be reached."""

    def __init__(self, fetch, wait=time.sleep):
        self._fetch = fetch
        self._wait = wait
        self._cache = {}

    def _get(self, path):
        for attempt in range(3):
            try:
                return self._fetch(path)
            except OSError:
                if attempt == 2:
                    raise
                self._wait(2 ** attempt)

    def _date(self, text):
        if text.endswith("Z"):
            text = text[:-1] + "+00:00"
        value = datetime.fromisoformat(text)
        if value.tzinfo is None:
            value = value.replace(tzinfo=timezone.utc)
        return value

    def entry(self, account, id):
        key = (account, id)
        if key not in self._cache:
            row = self._get(f"/{account}/entries/{id}")
            row["date"] = self._date(row["date"])
            self._cache[key] = row
        return self._cache[key]

    def entries(self, account):
        """All entries, newest first. Pages are numbered from 1 to body["pages"]."""
        rows = []
        page = 1
        while True:
            body = self._get(f"/{account}/entries?page={page}")
            rows += body["items"]
            if page >= body["pages"]:
                break
            page += 1
        for row in rows:
            row["date"] = self._date(row["date"])
        return sorted(rows, key=lambda r: r["date"], reverse=True)
