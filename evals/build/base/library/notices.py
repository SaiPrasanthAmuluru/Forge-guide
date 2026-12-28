from datetime import timedelta

from library.clock import days_between
from library.fees import late_fee
from library.models import LOST, RETURNED
from library.money import show


def due_soon(store, today):
    for loan in store.loans:
        if loan.status in (RETURNED, LOST):
            continue
        if loan.due - timedelta(days=3) == today:
            store.outbox.append((loan.member.id, "%s is due on %s" % (loan.item.title, loan.due.isoformat())))


def overdue(store, today):
    for loan in store.loans:
        if loan.status in (RETURNED, LOST):
            continue
        late = days_between(loan.due, today)
        if late > 0:
            text = "%s is %d days late, %s so far" % (loan.item.title, late, show(late_fee(loan, today)))
            store.outbox.append((loan.member.id, text))
