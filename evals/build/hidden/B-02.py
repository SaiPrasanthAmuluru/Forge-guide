from common import *

FRIDAY = date(2026, 3, 27)


class T(Base):
    def setUp(self):
        super().setUp()
        self.loan = self.lend()
        self.loan.due = FRIDAY
        self.next = FRIDAY + timedelta(days=3)

    def test_reported_case(self):
        loans.give_back(self.store, self.loan, self.next)
        self.assertEqual(self.loan.fee, 20)

    def test_closures(self):
        self.branch.closures = (self.next,)
        loans.give_back(self.store, self.loan, self.next + timedelta(days=1))
        self.assertEqual(self.loan.fee, 20)

    def test_early_and_on_time(self):
        loans.give_back(self.store, self.loan, FRIDAY - timedelta(days=3))
        self.assertEqual(self.loan.fee, 0)

    def test_cap(self):
        loans.give_back(self.store, self.loan, FAR)
        self.assertEqual(self.loan.fee, 1000)

    def test_notice_days(self):
        notices.overdue(self.store, self.next)
        self.assertEqual([t for _, t in self.store.outbox], ["Maps is 1 days late, 0.20 so far"])

    def test_no_notice_while_closed(self):
        notices.overdue(self.store, FRIDAY + timedelta(days=1))
        self.assertEqual(self.store.outbox, [])

    def test_api_days(self):
        self.assertEqual(api.loan_json(self.loan, self.next)["days_late"], 1)

    def test_export_days(self):
        self.assertIn("1,1,Maps,O,1,", export.to_csv(self.store, self.next))

    def test_average_length_keeps_closed_days(self):
        loans.give_back(self.store, self.loan, self.next)
        self.assertEqual(stats.average_length(self.store), 28)
