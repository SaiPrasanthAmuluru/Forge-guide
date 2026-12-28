import unittest
from datetime import date, timedelta

from library import api, audit, availability, bulk, export, holds, jobs, kiosk, loans, notices, pages, stats
from library.models import Branch, Item, Member
from library.rules import LoanError
from library.store import Store

MONDAY = date(2026, 3, 2)
FAR = date(2026, 12, 31)


class Base(unittest.TestCase):
    def setUp(self):
        self.store = Store()
        self.branch = Branch(1, "North")
        self.other = Branch(2, "South")
        self.ann = Member(1, "Ann", self.branch)
        self.bo = Member(2, "Bo", self.branch)
        self.desk = Member(3, "Desk", self.branch, staff=True)
        self.south = Member(4, "South desk", self.other, staff=True)
        self.book = Item(1, "Maps", "book", self.branch)

    def item(self, n, kind="book"):
        return Item(n, "Item %d" % n, kind, self.branch)

    def lend(self, item=None, who=None):
        return loans.lend(self.store, who or self.ann, item or self.book, MONDAY)
