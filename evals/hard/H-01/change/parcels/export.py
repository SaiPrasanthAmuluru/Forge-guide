from parcels.pricing import price


def to_csv(parcels):
    """One line per parcel for the accounting import."""
    lines = ["id,receiver,weight,price"]
    for p in parcels:
        lines.append(f"{p.id},{p.receiver},{p.weight},{price(p.weight)}")
    return "\n".join(lines) + "\n"
