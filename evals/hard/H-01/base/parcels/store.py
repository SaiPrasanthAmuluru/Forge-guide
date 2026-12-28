class Store:
    def __init__(self):
        self._rows = {}

    def add(self, parcel):
        self._rows[parcel.id] = parcel

    def get(self, id):
        return self._rows[id]

    def by_status(self, status):
        return [p for p in self._rows.values() if p.status == status]
