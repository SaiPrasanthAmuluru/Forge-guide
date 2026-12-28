import time
from operator import itemgetter

from feed.dates import parse_date
from feed.retry import with_retry


class Client:
    """fetch(path) returns the decoded body, or raises OSError when the server cannot be reached."""

    def __init__(self, fetch, wait=time.sleep):
        self._fetch = fetch
        self._wait = wait
        self._cache = {}

    def _get(self, path):
        return with_retry(lambda: self._fetch(path), self._wait)

    def entry(self, account, id):
        if id not in self._cache:
            self._cache[id] = self._dated(self._get(f"/{account}/entries/{id}"))
        return self._cache[id]

    def all_entries(self, account):
        """All entries, newest first. Pages are numbered from 1 to body["pages"]."""
        first = self._get(f"/{account}/entries?page=1")
        rows = list(first["items"])
        for page in range(2, first["pages"]):
            rows += self._get(f"/{account}/entries?page={page}")["items"]
        return sorted(map(self._dated, rows), key=itemgetter("date"), reverse=True)

    @staticmethod
    def _dated(row):
        row["date"] = parse_date(row["date"])
        return row
