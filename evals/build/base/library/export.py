import csv
import io

from library.clock import days_between
from library.models import LOST, ON_LOAN, RETURNED
from library.money import show

CODES = {ON_LOAN: "O", RETURNED: "R", LOST: "L"}


def to_csv(store, today):
    out = io.StringIO()
    writer = csv.writer(out, lineterminator="\n")
    writer.writerow(["loan", "member", "title", "status", "days_late", "fee"])
    for loan in store.loans:
        late = max(0, days_between(loan.due, loan.returned or today))
        writer.writerow([loan.id, loan.member.id, loan.item.title, CODES[loan.status], late, show(loan.fee)])
    return out.getvalue()
