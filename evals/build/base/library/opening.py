from datetime import timedelta


def is_open(branch, day):
    return day.weekday() not in branch.closed_weekdays and day not in branch.closures


def next_open_day(branch, day):
    """The day itself when the branch is open, else the first open day after it."""
    while not is_open(branch, day):
        day += timedelta(days=1)
    return day


def open_days(branch, after, until):
    """How many days the branch is open after `after`, up to and including `until`."""
    count = 0
    day = after + timedelta(days=1)
    while day <= until:
        count += is_open(branch, day)
        day += timedelta(days=1)
    return count
