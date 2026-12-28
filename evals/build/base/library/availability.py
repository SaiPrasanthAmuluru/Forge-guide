from library.models import RETURNED


def is_free(store, item):
    if item.id not in store.free:
        store.free[item.id] = all(loan.status == RETURNED for loan in store.loans_for(item))
    return store.free[item.id]


def forget(store, item):
    store.free.pop(item.id, None)
