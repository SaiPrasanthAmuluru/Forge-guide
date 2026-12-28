from datetime import timedelta

from library import audit, availability, holds
from library.fees import LOST_ITEM, late_fee
from library.models import LOST, ON_LOAN, RETURNED, Loan
from library.opening import next_open_day
from library.rules import LOAN_DAYS, MAX_RENEWALS, LoanError, check_borrow, check_staff


def lend(store, member, item, today):
    check_borrow(store, member)
    if not availability.is_free(store, item):
        raise LoanError("%s is not free" % item.title)
    due = next_open_day(item.branch, today + timedelta(days=LOAN_DAYS))
    loan = Loan(len(store.loans) + 1, member, item, today, due)
    store.loans.append(loan)
    availability.forget(store, item)
    audit.record(store, "lend", loan, member)
    return loan


def give_back(store, loan, today):
    if loan.status != ON_LOAN:
        raise LoanError("This loan is over")
    loan.fee += late_fee(loan, today)
    loan.status = RETURNED
    loan.returned = today
    availability.forget(store, loan.item)
    audit.record(store, "return", loan, loan.member)
    holds.tell_next(store, loan.item, today)


def mark_lost(store, user, loan):
    check_staff(user, loan.item.branch)
    if loan.status != ON_LOAN:
        raise LoanError("This loan is over")
    loan.fee += LOST_ITEM
    loan.status = LOST
    availability.forget(store, loan.item)
    audit.record(store, "lost", loan, user)


def renew(store, member, loan, today):
    if loan.member is not member:
        raise LoanError("This is not your loan")
    if loan.status != ON_LOAN:
        raise LoanError("This loan is over")
    if loan.renewals >= MAX_RENEWALS:
        raise LoanError("Renewed too often")
    loan.due = next_open_day(loan.item.branch, loan.due + timedelta(days=LOAN_DAYS))
    loan.renewals += 1
    audit.record(store, "renew", loan, member)
