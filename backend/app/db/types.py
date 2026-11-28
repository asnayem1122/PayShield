from __future__ import annotations

from decimal import Decimal
from typing import Any

from sqlalchemy import Integer
from sqlalchemy.engine import Dialect
from sqlalchemy.types import TypeDecorator


class BdtPaisaType(TypeDecorator[Decimal]):
    """Exact BDT Decimal <-> SQLite INTEGER paisa (1 BDT = 100 paisa)."""

    impl = Integer
    cache_ok = True

    def process_bind_param(
        self, value: Decimal | None, dialect: Dialect
    ) -> int | None:
        if value is None:
            return None
        if not isinstance(value, Decimal):
            raise TypeError(f"BdtPaisaType requires Decimal, got {type(value).__name__}")
        if not value.is_finite():
            raise ValueError("BdtPaisaType requires a finite Decimal")
        exp = value.as_tuple().exponent
        if not isinstance(exp, int) or exp < -2:
            raise ValueError("BDT amount cannot exceed 2 decimal places")
        return int((value * Decimal("100")).to_integral_exact())

    def process_result_value(
        self, value: Any, dialect: Dialect
    ) -> Decimal | None:
        if value is None:
            return None
        return (Decimal(int(value)) / Decimal("100")).quantize(Decimal("0.01"))
