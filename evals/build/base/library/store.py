class Store:
    def __init__(self):
        self.loans = []
        self.holds = []
        self.audit = []
        self.outbox = []
        self.free = {}

    def loans_of(self, member):
        return [loan for loan in self.loans if loan.member is member]

    def loans_for(self, item):
        return [loan for loan in self.loans if loan.item is item]

    def find(self, loan_id):
        for loan in self.loans:
            if loan.id == loan_id:
                return loan
        raise KeyError(loan_id)
