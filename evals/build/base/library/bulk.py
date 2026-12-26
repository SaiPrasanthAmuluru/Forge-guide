from library.loans import renew
from library.models import ON_LOAN
from library.rules import LoanError


def renew_all(store, member, today):
    """Renews what can be renewed. Returns the renewed loans and the reasons for the others."""
    done, skipped = [], []
    for loan in store.loans_of(member):
        if loan.status != ON_LOAN:
            continue
        try:
            renew(store, member, loan, today)
        except LoanError as error:
            skipped.append((loan.id, str(error)))
        else:
            done.append(loan)
    return done, skipped
