from library.models import Hold
from library.rules import LOAN_DAYS


def place(store, member, item, until):
    hold = Hold(member, item, until)
    store.holds.append(hold)
    return hold


def waiting(store, item, today):
    return [hold for hold in store.holds if hold.item is item and hold.until >= today]


def tell_next(store, item, today):
    queue = waiting(store, item, today)
    if queue:
        store.outbox.append((queue[0].member.id, "%s is ready for you" % item.title))


def longest_wait(store, item, today):
    """Days until a new hold is served when everyone before keeps the item for a full loan."""
    return (len(waiting(store, item, today)) + 1) * LOAN_DAYS
