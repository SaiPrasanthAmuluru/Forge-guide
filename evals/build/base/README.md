# Library loans

Lends items (books, magazines, DVDs, games) for several branches. Everything runs in one process; data is kept in `Store`.
Run the tests with `python3 -m unittest`.

## Rules

- A member may have 5 loans at a time. Loans that are over do not count.
- Loans last 21 days and may be renewed twice; a renewal adds one loan period to the due date.
- An item is never due on a day the branch is closed: the due date moves to the next open day.
- Late items cost 0.20 a day, 10.00 at most. Days the branch is closed are not charged and are not counted as late.
- A lost item costs 25.00.
- Staff act only for their own branch.
- Every change to a loan is written to the audit log.
- A hold is a place in the queue for an item. It ends after its `until` day.
- Free or not is cached per item; whoever changes a loan clears it.
- The accounting export is read by another system: one row per loan, a one-letter code per status.
