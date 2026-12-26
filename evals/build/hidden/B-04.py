from common import *


class T(Base):
    def days(self, kind):
        return (self.lend(self.item(20, kind)).due - MONDAY).days

    def test_each_kind(self):
        self.assertEqual([(self.lend(self.item(n, k)).due - MONDAY).days for n, k in ((20, "book"), (21, "magazine"), (22, "dvd"))], [21, 14, 7])

    def test_unknown_kind_still_works(self):
        self.assertEqual(self.days("game"), 21)

    def test_due_date_still_moves_to_open_day(self):
        self.branch.closures = (date(2026, 3, 9),)
        self.assertEqual(self.days("dvd"), 8)

    def test_renew(self):
        loan = self.lend(self.item(20, "dvd"))
        loans.renew(self.store, self.ann, loan, MONDAY)
        self.assertEqual((loan.due - MONDAY).days, 14)

    def test_kiosk(self):
        self.lend(self.item(20, "dvd"))
        self.assertEqual(kiosk.renew(self.store, self.ann, 1, MONDAY), "Yours until 2026-03-16")

    def test_auto_renew(self):
        self.ann.auto_renew = True
        loan = self.lend(self.item(20, "magazine"))
        jobs.auto_renew(self.store, loan.due - timedelta(days=1))
        self.assertEqual((loan.due - MONDAY).days, 28)

    def test_longest_wait(self):
        self.assertEqual(holds.longest_wait(self.store, self.item(20, "dvd"), MONDAY), 7)
        self.assertEqual(holds.longest_wait(self.store, self.book, MONDAY), 21)

    def test_help_text(self):
        text = pages.help_page()
        self.assertTrue("14" in text and "7" in text.replace("21", ""), text)
        self.assertNotIn("any item for 21", text)

    def test_readme(self):
        text = open("README.md").read()
        self.assertNotIn("Loans last 21 days and may", text)
