import sys
from pathlib import Path
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from fetch_prices import parse_turkish_price


class TurkishPriceParserTests(unittest.TestCase):
    def test_turkish_decimal_format(self):
        self.assertEqual(parse_turkish_price("62,50"), 62.50)

    def test_thousands_separator(self):
        self.assertEqual(parse_turkish_price("1.234,56"), 1234.56)

    def test_rejects_invalid_price(self):
        with self.assertRaises(ValueError):
            parse_turkish_price("ücretsiz")


if __name__ == "__main__":
    unittest.main()
