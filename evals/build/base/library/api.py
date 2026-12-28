from library import loans
from library.clock import days_between
from library.rules import LoanError


def loan_json(loan, today):
    return {
        "id": loan.id,
        "title": loan.item.title,
        "status": loan.status,
        "due": loan.due.isoformat(),
        "days_late": max(0, days_between(loan.due, loan.returned or today)),
        "fee": loan.fee,
    }


def renew(store, member, loan_id, today):
    try:
        loan = store.find(loan_id)
        loans.renew(store, member, loan, today)
    except KeyError:
        return {"error": "No such loan"}
    except LoanError as error:
        return {"error": str(error)}
    return loan_json(loan, today)
