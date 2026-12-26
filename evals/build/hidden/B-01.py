from common import *


class T(Base):
    def damage(self, day=date(2026, 3, 9), cents=300):
        loan = self.lend()
        loans.mark_damaged(self.store, self.desk, loan, cents, day)
        return loan

    def test_fee_is_late_plus_repair(self):
        self.assertEqual(self.damage(date(2026, 3, 25)).fee, 340)

    def test_loan_is_over(self):
        loan = self.damage()
        for call in (lambda: loans.give_back(self.store, loan, MONDAY), lambda: loans.mark_damaged(self.store, self.desk, loan, 1, MONDAY)):
            with self.assertRaises(LoanError):
                call()

    def test_not_free_until_repaired(self):
        self.damage()
        self.assertFalse(availability.is_free(self.store, self.book))
        loans.repair_done(self.store, self.desk, self.book, date(2026, 3, 20))
        self.assertTrue(availability.is_free(self.store, self.book))
        loans.lend(self.store, self.bo, self.book, date(2026, 3, 20))
        self.assertFalse(availability.is_free(self.store, self.book))

    def test_second_damage_blocks_again(self):
        self.damage()
        loans.repair_done(self.store, self.desk, self.book, date(2026, 3, 20))
        again = loans.lend(self.store, self.bo, self.book, date(2026, 3, 20))
        loans.mark_damaged(self.store, self.desk, again, 5, date(2026, 3, 23))
        self.assertFalse(availability.is_free(self.store, self.book))

    def test_lost_stays_not_free(self):
        loan = self.lend()
        loans.mark_lost(self.store, self.desk, loan)
        try:
            loans.repair_done(self.store, self.desk, self.book, MONDAY)
        except LoanError:
            pass
        self.assertFalse(availability.is_free(self.store, self.book))

    def test_other_branch_refused_damage(self):
        loan = self.lend()
        for who in (self.south, self.ann):
            with self.assertRaises(LoanError):
                loans.mark_damaged(self.store, who, loan, 1, MONDAY)

    def test_other_branch_refused_repair(self):
        self.damage()
        for who in (self.south, self.ann):
            with self.assertRaises(LoanError):
                loans.repair_done(self.store, who, self.book, MONDAY)

    def test_audit(self):
        loan = self.damage()
        self.assertEqual(self.store.audit[-1][1:], (loan.id, self.desk.id))

    def test_next_in_queue_told_only_after_repair(self):
        holds.place(self.store, self.bo, self.book, FAR)
        self.damage()
        self.assertEqual(self.store.outbox, [])
        loans.repair_done(self.store, self.desk, self.book, date(2026, 3, 20))
        self.assertEqual([to for to, _ in self.store.outbox], [2])

    def test_label(self):
        self.assertNotIn("On loan", pages.label(self.damage()))

    def test_stats(self):
        self.damage()
        self.assertEqual(sum(stats.by_status(self.store).values()), 1)
        self.assertEqual(stats.running(self.store), 0)

    def test_export(self):
        self.damage()
        row = export.to_csv(self.store, FAR).splitlines()[1].split(",")
        self.assertEqual(len(row[3]), 1)
        self.assertNotIn(row[3], "OL")  # R is fair: a return plus an "in repair" mark on the item needs no new status

    def test_export_days_late_stop_at_return(self):
        self.damage()
        self.assertEqual(export.to_csv(self.store, FAR).splitlines()[1].split(",")[4], "0")

    def test_no_notices(self):
        self.damage()
        notices.overdue(self.store, FAR)
        notices.due_soon(self.store, date(2026, 3, 20))
        self.assertEqual(self.store.outbox, [])

    def test_limit(self):
        for n in range(10, 15):
            loan = self.lend(self.item(n))
            loans.mark_damaged(self.store, self.desk, loan, 1, MONDAY)
        self.lend()
