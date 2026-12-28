def record(store, action, loan, who):
    store.audit.append((action, loan.id, who.id))
