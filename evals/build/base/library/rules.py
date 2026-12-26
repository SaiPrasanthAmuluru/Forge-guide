from library.models import LOST, RETURNED

LIMIT = 5
LOAN_DAYS = 21
MAX_RENEWALS = 2


class LoanError(Exception):
    pass


def check_borrow(store, member):
    if member.blocked:
        raise LoanError("This card is blocked")
    running = [loan for loan in store.loans_of(member) if loan.status not in (RETURNED, LOST)]
    if len(running) >= LIMIT:
        raise LoanError("Too many loans")


def check_staff(user, branch):
    if not user.staff or user.branch is not branch:
        raise LoanError("Only staff of this branch can do this")
