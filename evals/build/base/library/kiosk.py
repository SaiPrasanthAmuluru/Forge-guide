"""The self-service screen at the door. It answers with one line of text."""
from datetime import timedelta

from library import audit, loans
from library.models import ON_LOAN
from library.opening import next_open_day
from library.rules import LOAN_DAYS, MAX_RENEWALS, LoanError

ASK = "Please ask at the desk"


def give_back(store, loan, today):
    try:
        loans.give_back(store, loan, today)
    except LoanError:
        return ASK
    return "Thank you"


def renew(store, card, loan_id, today):
    loan = store.find(loan_id)
    if loan.member is not card or loan.status != ON_LOAN or loan.renewals >= MAX_RENEWALS:
        return ASK
    loan.due = next_open_day(loan.item.branch, loan.due + timedelta(days=LOAN_DAYS))
    loan.renewals += 1
    audit.record(store, "renew", loan, card)
    return "Yours until %s" % loan.due.isoformat()
