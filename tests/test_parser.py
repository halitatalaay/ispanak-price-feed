import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from fetch_prices import parse_prices


def test_currency_formats():
    assert parse_prices("Nohut 1 kg 62,50₺") == [62.50]
    assert parse_prices("Fiyat ₺ 194, 95 Money'li fiyat ₺ 144, 95") == [194.95, 144.95]
    assert parse_prices("Normal 62,50 TL Kampanya 52,75 TL") == [62.50, 52.75]
