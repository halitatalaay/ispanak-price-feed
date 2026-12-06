import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))

from fetch_prices import parse_turkish_price, quantity_from_name


class BasicPriceParserTests(unittest.TestCase):
    def test_currency_formats(self):
        self.assertEqual(parse_turkish_price("62,50"), 62.50)
        self.assertEqual(parse_turkish_price("1.234,56"), 1234.56)

    def test_quantities(self):
        self.assertEqual(quantity_from_name("Nohut 1 kg"), "1 kg")
        self.assertEqual(quantity_from_name("Su 6 x 200 ml"), "1200 ml")


if __name__ == "__main__":
    unittest.main()
