from datetime import datetime, timezone
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))

from fetch_prices import parse_turkish_price, quantity_from_name


def test_currency_formats():
    assert parse_turkish_price("62,50") == 62.50
    assert parse_turkish_price("1.234,56") == 1234.56
    assert quantity_from_name("Nohut 1 kg") == "1 kg"
