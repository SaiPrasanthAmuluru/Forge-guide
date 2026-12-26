TIERS = [(5, 4), (20, 9)]
HEAVY = 15


def price(weight):
    for limit, cost in TIERS:
        if weight < limit:
            return cost
    return HEAVY
