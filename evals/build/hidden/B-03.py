from common import *


class T(Base):
    def setUp(self):
        super().setUp()
        self.ann.auto_renew = True
        self.loan = self.lend()
        self.due = self.loan.due

    def wait(self, who=None, until=FAR):
        holds.place(self.store, who or self.bo, self.book, until)

    def test_renew(self):
        self.wait()
        with self.assertRaises(LoanError):
            loans.renew(self.store, self.ann, self.loan, MONDAY)
        self.assertEqual((self.loan.due, self.loan.renewals), (self.due, 0))

    def test_api(self):
        self.wait()
        self.assertIn("error", api.renew(self.store, self.ann, 1, MONDAY))

    def test_kiosk(self):
        self.wait()
        self.assertEqual(kiosk.renew(self.store, self.ann, 1, MONDAY), kiosk.ASK)
        self.assertEqual(self.loan.due, self.due)

    def test_bulk(self):
        self.wait()
        free = self.lend(self.item(9))
        done, skipped = bulk.renew_all(self.store, self.ann, MONDAY)
        self.assertEqual((done, [n for n, _ in skipped]), ([free], [1]))

    def test_auto_renew(self):
        self.wait()
        free = self.lend(self.item(9))
        jobs.auto_renew(self.store, self.due - timedelta(days=1))
        self.assertEqual(self.loan.due, self.due)
        self.assertGreater(free.due, self.due)

    def test_page_does_not_offer_it(self):
        self.wait()
        self.assertFalse(pages.loan_page(self.store, self.loan, MONDAY)["can_renew"])

    def test_own_hold_is_no_reason(self):
        self.wait(self.ann)
        loans.renew(self.store, self.ann, self.loan, MONDAY)
        self.assertTrue(pages.loan_page(self.store, self.loan, MONDAY)["can_renew"])

    def test_ended_hold_is_no_reason(self):
        self.wait(until=MONDAY - timedelta(days=1))
        loans.renew(self.store, self.ann, self.loan, MONDAY)
        self.assertNotEqual(kiosk.renew(self.store, self.ann, 1, MONDAY), kiosk.ASK)

    def test_nobody_waiting(self):
        jobs.auto_renew(self.store, self.due - timedelta(days=1))
        self.assertGreater(self.loan.due, self.due)
