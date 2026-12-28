import unittest
from datetime import date

from library import api, bulk, export, holds, jobs, kiosk, loans, pages, stats
from library.models import Branch, Item, Member
from library.rules import LoanError
from library.store import Store

MONDAY = date(2026, 3, 2)


class LibraryTest(unittest.TestCase):
    def setUp(self):
        self.store = Store()
        self.branch = Branch(1, "North")
        self.ann = Member(1, "Ann", self.branch)
        self.bo = Member(2, "Bo", self.branch)
        self.desk = Member(3, "Desk", self.branch, staff=True)
        self.book = Item(1, "Maps", "book", self.branch)

    def test_lend_and_return(self):
        loan = loans.lend(self.store, self.ann, self.book, MONDAY)
        self.assertEqual(loan.due, date(2026, 3, 23))
        with self.assertRaises(LoanError):
            loans.lend(self.store, self.bo, self.book, MONDAY)
        holds.place(self.store, self.bo, self.book, date(2026, 4, 30))
        loans.give_back(self.store, loan, date(2026, 3, 25))
        self.assertEqual(loan.fee, 40)
        self.assertEqual(self.store.outbox, [(2, "Maps is ready for you")])

    def test_renew(self):
        loan = loans.lend(self.store, self.ann, self.book, MONDAY)
        self.assertEqual(kiosk.renew(self.store, self.ann, 1, MONDAY), "Yours until 2026-04-13")
        self.assertEqual(api.renew(self.store, self.ann, 1, MONDAY)["due"], "2026-05-04")
        self.assertEqual(bulk.renew_all(self.store, self.ann, MONDAY), ([], [(1, "Renewed too often")]))
        self.assertFalse(pages.loan_page(self.store, loan, MONDAY)["can_renew"])

    def test_auto_renew(self):
        self.ann.auto_renew = True
        loan = loans.lend(self.store, self.ann, self.book, MONDAY)
        jobs.nightly(self.store, date(2026, 3, 22))
        self.assertEqual(loan.due, date(2026, 4, 13))

    def test_lost(self):
        loan = loans.lend(self.store, self.ann, self.book, MONDAY)
        loans.mark_lost(self.store, self.desk, loan)
        self.assertEqual(pages.label(loan), "Lost")
        self.assertEqual(stats.by_status(self.store)["lost"], 1)
        self.assertIn("1,1,Maps,L,0,25.00", export.to_csv(self.store, MONDAY))


if __name__ == "__main__":
    unittest.main()
