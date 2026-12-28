from library.clock import days_between

PER_DAY = 20
MOST = 1000
LOST_ITEM = 2500


def late_fee(loan, day):
    late = max(0, days_between(loan.due, day))
    return min(late * PER_DAY, MOST)
