from datetime import timedelta

from library import audit, notices
from library.models import ON_LOAN
from library.opening import next_open_day
from library.rules import LOAN_DAYS, MAX_RENEWALS


def auto_renew(store, today):
    """Renews what is due tomorrow for members who asked for it."""
    for loan in store.loans:
        if loan.status != ON_LOAN or not loan.member.auto_renew or loan.renewals >= MAX_RENEWALS:
            continue
        if loan.due - timedelta(days=1) == today:
            loan.due = next_open_day(loan.item.branch, loan.due + timedelta(days=LOAN_DAYS))
            loan.renewals += 1
            audit.record(store, "renew", loan, loan.member)


def nightly(store, today):
    auto_renew(store, today)
    notices.due_soon(store, today)
    notices.overdue(store, today)
