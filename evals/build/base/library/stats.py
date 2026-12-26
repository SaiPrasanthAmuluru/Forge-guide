from library.clock import days_between
from library.models import LOST, ON_LOAN, RETURNED


def by_status(store):
    counts = {ON_LOAN: 0, RETURNED: 0, LOST: 0}
    for loan in store.loans:
        counts[loan.status] += 1
    return counts


def running(store):
    return len([loan for loan in store.loans if loan.status not in (RETURNED, LOST)])


def average_length(store):
    """Mean number of days an item was away, closed days included."""
    lengths = [days_between(loan.start, loan.returned) for loan in store.loans if loan.status == RETURNED]
    return sum(lengths) / len(lengths) if lengths else 0
