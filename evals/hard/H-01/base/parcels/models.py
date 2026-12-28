class Parcel:
    def __init__(self, id, owner_id, receiver, weight, status="new"):
        self.id = id
        self.owner_id = owner_id
        self.receiver = receiver
        self.weight = weight
        self.status = status
