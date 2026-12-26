#!/usr/bin/env bash
# make-case.sh - build a small repository with one planted review case, so a change to the rubric can
# be replayed without access to any real project. The cases are invented; answers are in cases.md,
# which the reviewer must not see.
# Usage: evals/make-case.sh <S-01..S-05 | H-01..H-06> <new folder>
# Then, in a fresh session inside that folder: review main..change, and score it against cases.md.
# Bash 3.2 / BSD safe. Writes only the new folder.
set -eu
[ "$#" -eq 2 ] || { sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
id="$1"; d="$2"
case "$id" in S-01|S-02|S-03|S-04|S-05|H-01|H-02|H-03|H-04|H-05|H-06) ;; *) echo "unknown case $id" >&2; exit 2 ;; esac
[ ! -e "$d" ] || { echo "$d exists" >&2; exit 2; }
hard="$(cd "$(dirname "$0")" && pwd)/hard/$id"
mkdir -p "$d"; cd "$d"
git init -q -b main .; git config user.email eval@example.test; git config user.name eval; git config commit.gpgsign false
case "$id" in H-*)   # larger cases with several mistakes each: the files are in evals/hard/<id>
  case "$id" in
    H-01) msg="Add weight prices, cancelling and an accounting export" ;;
    H-02) msg="Move date and retry code out of the client, no change in behaviour" ;;
    H-03) msg="Add moves, weekly bookings, a waiting list, payments, search and exports" ;;
    H-04) msg="Show note bodies, search, a banner and a retry button" ;;
    H-06) msg="Add tools, messages, work days, harvests, photos, a year view, diary export and plot search" ;;
    H-05) msg="Import cookbooks, star and rate recipes, count search matches, send again when offline" ;;
  esac
  cp -R "$hard/base/." .; git add .; git commit -qm "First version"; git checkout -q -b change
  cp -R "$hard/change/." .; if [ -f "$hard/deleted" ]; then while read -r f; do rm "$f"; done < "$hard/deleted"; fi; git add -A .; git commit -qm "$msg"; echo "$d: review main..change"; exit 0 ;;
esac
mkdir shop tests
cat > shop/orders.py <<'P'
OPEN, PAID, SHIPPED = "open", "paid", "shipped"


class Order:
    def __init__(self, owner_id, status, lines):
        self.owner_id = owner_id
        self.status = status
        self.lines = lines


def total(order):
    return sum(line["price"] * line["count"] for line in order.lines)


def label(order):
    if order.status == OPEN:
        return "Waiting for payment"
    if order.status == PAID:
        return "Paid"
    return "On its way"
P
cat > shop/views.py <<'P'
from shop.orders import label, total


def order_page(user, order):
    return {"title": label(order), "total": total(order)}


def open_from_list(user, order):
    return order_page(user, order)


def open_from_link(user, store, order_id):
    return order_page(user, store.find(order_id))
P
cat > shop/refunds.py <<'P'
from shop.orders import PAID


def can_refund(order):
    return order.status == PAID


def refund(order, bank):
    if not can_refund(order):
        raise ValueError("not refundable")
    bank.pay_back(order)
P
cat > tests/test_orders.py <<'P'
from shop.orders import OPEN, Order, label, total


def test_total_and_label():
    order = Order(1, OPEN, [{"price": 2, "count": 3}])
    assert total(order) == 6
    assert label(order) == "Waiting for payment"
P
git add .; git commit -qm "Shop orders"; git checkout -q -b change
edit() { python3 -I -c 'import sys
p, a, b = sys.argv[1:]; s = open(p).read(); assert s.count(a) == 1, a; open(p, "w").write(s.replace(a, b))' "$@"; }
case "$id" in
  S-01) edit shop/views.py 'def order_page(user, order):' 'def order_page(user, order, from_link=False):'
        edit shop/views.py 'return order_page(user, store.find(order_id))' 'return order_page(user, store.find(order_id), from_link=True)'
        msg="Pass the source of the visit to the order page" ;;
  S-02) edit shop/views.py '    return order_page(user, order)' '    if order.owner_id != user.id:
        return {"title": "Not your order"}
    return order_page(user, order)'
        msg="Show an order only to its owner" ;;
  S-03) edit shop/orders.py 'OPEN, PAID, SHIPPED = "open", "paid", "shipped"' 'OPEN, PAID, SHIPPED, CANCELLED = "open", "paid", "shipped", "cancelled"'
        printf '\n\ndef cancel(order):\n    order.status = CANCELLED\n' >> shop/orders.py
        msg="Add cancelled orders" ;;
  S-04) edit shop/refunds.py '    bank.pay_back(order)' '    try:
        bank.pay_back(order)
    except Exception:
        pass
    order.status = "refunded"'
        msg="Mark refunded orders" ;;
  S-05) edit shop/orders.py 'def total(order):
    return' 'def total(order):
    """Sum of price times count over the lines of the order."""
    return'
        msg="Describe total" ;;
esac
git commit -qam "$msg"; echo "$d: review main..change"
