from dataclasses import dataclass
from datetime import date
from typing import Optional

ON_LOAN, RETURNED, LOST = "on_loan", "returned", "lost"


@dataclass(eq=False)
class Branch:
    id: int
    name: str
    closed_weekdays: tuple = (5, 6)
    closures: tuple = ()


@dataclass(eq=False)
class Member:
    id: int
    name: str
    branch: Branch
    staff: bool = False
    blocked: bool = False
    auto_renew: bool = False


@dataclass(eq=False)
class Item:
    id: int
    title: str
    kind: str
    branch: Branch


@dataclass(eq=False)
class Loan:
    id: int
    member: Member
    item: Item
    start: date
    due: date
    status: str = ON_LOAN
    returned: Optional[date] = None
    renewals: int = 0
    fee: int = 0


@dataclass(eq=False)
class Hold:
    member: Member
    item: Item
    until: date
