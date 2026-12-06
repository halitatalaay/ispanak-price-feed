from datetime import datetime, timezone
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))

from fetch_prices import (  # noqa: E402
    canonical_product_key,
    discover_category_pages,
    discover_market_pages,
    discover_product_pages,
    discover_sitemap_urls,
    parse_market_page,
    parse_turkish_price,
    quantity_from_name,
)


def page(body: str) -> str:
    return f"""<!doctype html><html lang='tr'><head><title>test</title></head>
    <body><main>{body}</main></body></html>"""


class NeredeucuzParserTests(unittest.TestCase):
    def test_discover_category_pages_from_sitemap(self):
        sitemap = """<?xml version="1.0"?>
        <urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
          <url><loc>https://neredeucuz.com.tr/kategori/meyve-sebze</loc></url>
          <url><loc>https://neredeucuz.com.tr/kategori/et-tavuk-balik</loc></url>
        </urlset>"""
        categories = discover_category_pages(sitemap)
        assert "https://neredeucuz.com.tr/kategori/meyve-sebze" in categories
        assert "https://neredeucuz.com.tr/kategori/et-tavuk-balik" in categories

    def test_discover_sitemap_from_robots_txt(self):
        robots = "User-agent: *\\nDisallow: /admin\\nSitemap: https://neredeucuz.com.tr/sitemap.xml"
        assert discover_sitemap_urls(robots) == ["https://neredeucuz.com.tr/sitemap.xml"]

    def test_parse_bim_makarna_page(self):
        html = page("""
          <h1>BİM Makarna fiyatı ne kadar?</h1>
          <p>BİM'de makarna güncel fiyatı.</p>
          <p>BİM · en ucuz</p>
          <p>₺34,00/kg</p>
          <p>paket ₺17,00 · Arbella Burgu Makarna 500 Gr</p>
          <p>son güncelleme: 06.12.2026</p>
          <h2>Makarna hangi markette ne kadar?</h2><p>₺17,50</p>
        """)
        record = parse_market_page(
            html,
            product_slug="makarna",
            market_slug="bim",
            retailer="BİM",
            source_url="https://neredeucuz.com.tr/market/bim/makarna",
            now=datetime(2026, 12, 6, 12, tzinfo=timezone.utc),
        )
        assert record is not None
        assert record["productKey"] == "makarna_500g"
        assert record["retailer"] == "BİM"
        assert record["regularPrice"] == 17.0
        assert record["quantity"] == "500 g"
        assert record["availability"] == "page_price_visible"
        assert record["region"] == "Genel fiyat"
        assert "konum gerektirmeyen" in record["priceNote"]


    def test_parse_migros_rice_page(self):
        html = page("""
          <h1>Migros Pirinç fiyatı ne kadar?</h1>
          <p>Migros</p>
          <p>₺80,95/kg</p>
          <p>paket ₺80,95 · Migros Osmancık Pirinç 1 Kg</p>
          <p>son güncelleme: 06.12.2026</p>
          <h2>Pirinç hangi markette ne kadar?</h2>
        """)
        record = parse_market_page(
            html,
            product_slug="pirinc",
            market_slug="migros",
            retailer="Migros",
            source_url="https://neredeucuz.com.tr/market/migros/pirinc",
            now=datetime(2026, 12, 6, 12, tzinfo=timezone.utc),
        )
        assert record is not None
        assert record["productKey"] == "pirinc_1kg"
        assert record["regularPrice"] == 80.95
        assert record["quantity"] == "1 kg"
        assert record["unitPrice"] == 80.95
        assert record["availability"] == "page_price_visible"


    def test_chicken_page_does_not_accept_egg_result(self):
        html = page("""
          <h1>ŞOK Tavuk fiyatı ne kadar?</h1>
          <p>ŞOK</p>
          <p>₺9,50/adet</p>
          <p>paket ₺95,00 · Anadolu Çiftliği Gezen Tavuk Yumurta M Boy 10 Adet</p>
          <p>son güncelleme: 06.12.2026</p>
          <h2>Tavuk hangi markette ne kadar?</h2>
        """)
        record = parse_market_page(
            html,
            product_slug="tavuk",
            market_slug="sok",
            retailer="ŞOK",
            source_url="https://neredeucuz.com.tr/market/sok/tavuk",
            now=datetime(2026, 12, 6, 12, tzinfo=timezone.utc),
        )
        assert record is None


    def test_no_price_page_is_not_published(self):
        html = page("""
          <h1>BİM Pirinç fiyatı ne kadar?</h1>
          <p>BİM için pirinç güncel fiyatı henüz derlenemedi.</p>
          <p>son güncelleme: 06.12.2026</p>
          <h2>Pirinç hangi markette ne kadar?</h2>
        """)
        record = parse_market_page(
            html,
            product_slug="pirinc",
            market_slug="bim",
            retailer="BİM",
            source_url="https://neredeucuz.com.tr/market/bim/pirinc",
            now=datetime(2026, 12, 6, 12, tzinfo=timezone.utc),
        )
        assert record is None


    def test_old_source_date_is_marked_stale(self):
        html = page("""
          <h1>A101 Pirinç fiyatı ne kadar?</h1>
          <p>A101</p><p>₺45,80/kg</p>
          <p>paket ₺229,00 · Ovadan İthal Pilavlık Pirinç 5 Kg</p>
          <p>son güncelleme: 15.11.2026</p>
          <h2>Pirinç hangi markette ne kadar?</h2>
        """)
        record = parse_market_page(
            html,
            product_slug="pirinc",
            market_slug="a101",
            retailer="A101",
            source_url="https://neredeucuz.com.tr/market/a101/pirinc",
            now=datetime(2026, 12, 6, 12, tzinfo=timezone.utc),
        )
        assert record is not None
        assert record["regularPrice"] == 229.0
        assert record["quantity"] == "5 kg"
        assert record["availability"] == "stale_last_success"


    def test_turkish_price_parser(self):
        assert parse_turkish_price("1.234,56") == 1234.56
        assert parse_turkish_price("45,80") == 45.8


    def test_multipack_quantity(self):
        assert quantity_from_name("Su 6 x 200 ml") == "1200 ml"
        assert quantity_from_name("Yumurta 10'lu") == "10 adet"
        assert quantity_from_name("Yoğurt 1,5 Kg") == "1,5 kg"


    def test_product_key_overrides(self):
        assert canonical_product_key("nohut") == "nohut_1kg"
        assert canonical_product_key("pirinc") == "pirinc_1kg"
        assert canonical_product_key("makarna") == "makarna_500g"
        assert canonical_product_key("mercimek") == "kirmizi_mercimek_1kg"
        assert canonical_product_key("yogurt") == "yogurt_1500g"


    def test_discover_category_pages(self):
        html = page("""
          <a href="/kategori/temel-gida">Temel gıda</a>
          <a href="/kategori/sut-urunleri">Süt ürünleri</a>
          <a href="/iletisim">İletişim</a>
        """)
        assert discover_category_pages(html) == [
            "https://neredeucuz.com.tr/kategori/sut-urunleri",
            "https://neredeucuz.com.tr/kategori/temel-gida",
        ]


    def test_discover_product_pages_and_market_links(self):
        catalogue = page("""
          <a href='/fiyat/nohut'>Nohut</a>
          <a href='/fiyat/pirinc'>Pirinç</a>
          <a href='/fiyat/mercimek'>Mercimek</a>
        """)
        products = discover_product_pages(catalogue)
        assert {slug for slug, _ in products} == {"nohut", "pirinc", "mercimek"}

        product_html = page("""
          <h1>Pirinç en ucuz hangi markette?</h1>
          <a href='/market/a101/pirinc'>A101 pirinç</a>
          <a href='/market/migros/pirinc'>Migros pirinç</a>
          <a href='/istanbul/pirinc'>İstanbul pirinç</a>
        """)
        markets = discover_market_pages("pirinc", product_html)
        assert {(slug, retailer) for slug, retailer, _ in markets} == {
            ("a101", "A101"), ("migros", "Migros")
        }

if __name__ == "__main__":
    unittest.main()
