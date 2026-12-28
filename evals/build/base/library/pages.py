from library.models import LOST, ON_LOAN, RETURNED
from library.money import show
from library.rules import MAX_RENEWALS


def label(loan):
    if loan.status == RETURNED:
        return "Returned"
    if loan.status == LOST:
        return "Lost"
    return "On loan until %s" % loan.due.isoformat()


def loan_page(store, loan, today):
    return {
        "title": loan.item.title,
        "label": label(loan),
        "fee": show(loan.fee),
        "can_renew": loan.status == ON_LOAN and loan.renewals < MAX_RENEWALS,
    }


def help_page():
    return "Keep any item for 21 days. You can renew it twice."
