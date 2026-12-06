#!/usr/bin/env python3
"""Conservative public product-page price reader for the ispanak prototype.

Only prices found in a product-specific context are accepted. Page-wide price
fallbacks are intentionally disabled because they can mix unrelated products.
No login, CAPTCHA solving, private API calls, proxy rotation or access-control
bypass is used.
"""
from __future__ import annotations

import json
import logging
import re
import time
import unicodedata
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterator
from urllib.parse import urlparse

import requests
from bs4 import BeautifulSoup

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data" / "prices.json"
TIMEOUT = 25
MAX_BYTES = 8 * 1024 * 1024
MAX_PRODUCT_CONTEXT_CHARS = 1800
USER_AGENT = "IspanakPriceReader/1.1 (public product-page reader)"

logging.basicConfig(level=logging.INFO, format="%(levelname)s: %(message)s")
log = logging.getLogger("ispanak-prices")

# First version deliberately monitors only one comparable test product:
# chickpeas, 1 kg. Add more products only with product-specific public URLs.
SOURCES = [
    {
        "retailer": "BİM",
        "source_id": "bim_nohut_1kg",
        "url": "https://www.bim.com.tr/aktuel-urunler/nohut-1-12/aktuel.aspx",
        "product_key": "nohut_1kg",
        "target_terms": ["nohut"],
        "quantity_terms": ["1 kg", "1000 g", "1000gr", "1.000 g"],
        "parser": "product_context",
        "region": None,
    },
    {
        "retailer": "ŞOK",
        "source_id": "sok_nohut_1kg",
        "url": "https://www.sokmarket.com.tr/anadolu-mutfagi-nohut-1-kg-p-9054",
        "product_key": "nohut_1kg",
        "target_terms": ["anadolu mutfağı", "nohut"],
        "quantity_terms": ["1 kg", "1000 g", "1000gr"],
        "parser": "product_context",
        "region": None,
    },
    {
        "retailer": "CarrefourSA",
        "source_id": "carrefour_nohut_1kg",
        "url": "https://www.carrefoursa.com/carrefour-nohut-1-kg-p-30464709",
        "product_key": "nohut_1kg",
        "target_terms": ["carrefour", "nohut"],
        "quantity_terms": ["1 kg", "1000 g", "1000gr"],
        "parser": "product_context",
        "region": "Teslimat bölgesine göre değişebilir; sayfada seçili bölge doğrulanmalı.",
    },
    {
        "retailer": "Migros / Migroskop",
        "source_id": "migroskop_reis_nohut_1kg",
        "url": "https://migroskop.migros.com.tr/migroskop",
        "product_key": "nohut_1kg",
        "target_terms": ["reis", "koçbaşı", "nohut"],
        "quantity_terms": ["1 kg", "1000 g", "1000gr"],
        "parser": "product_context",
        "region": "Migroskop kampanya kataloğu; standart Sanal Market fiyatı olarak kabul edilmez.",
    },
    {
        "retailer": "Yemeksepeti / KOOP Market",
        "source_id": "yemeksepeti_koop_nohut_1kg",
        "url": "https://www.yemeksepeti.com/shop/z1xy/koop-market-z1xy/category/8b9cf634-8c29-465f-9bc0-d998c09d088c",
        "product_key": "nohut_1kg",
        "target_terms": ["tarım kredi", "nohut"],
        "quantity_terms": ["1 kg", "1000 g", "1000gr"],
        "parser": "product_context",
        "region": "Mağaza ve teslimat bölgesine göre değişebilir.",
    },
]

NOT_CONFIGURED = [
    {"retailer": "A101", "reason": "Bu sürümde sabit ve herkese açık ürün-fiyat sayfası doğrulanmadı."},
    {"retailer": "Getir", "reason": "Ürün ve fiyat listesi teslimat adresine/uygulama bağlamına göre sunuluyor."},
    {"retailer": "Trendyol Hızlı Market", "reason": "Market ve fiyat listesi teslimat bölgesine bağlı; kararlı genel ürün sayfası doğrulanmadı."},
]

PRICE_RE = re.compile(
    r"(?:₺\s*)?(\d{1,3}(?:\.\d{3})*|\d+)[,.]\s*(\d{2})\s*(?:₺|TL)"
    r"|(?:₺\s*)(\d{1,3}(?:\.\d{3})*|\d+)[,.]\s*(\d{2})",
    re.IGNORECASE,
)
PROMO_RE = re.compile(r"indirim|kampanya|money|yerine|önce|once|eski fiyat|liste fiyat", re.I)


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")


def normalize_text(value: str) -> str:
    value = value.casefold().replace("ı", "i")
    value = unicodedata.normalize("NFKD", value)
    value = "".join(ch for ch in value if not unicodedata.combining(ch))
    return " ".join(value.split())


def parse_prices(text: str) -> list[float]:
    """Read currency-labelled amounts only; never treat bare weights/SKUs as prices."""
    normalized = re.sub(r"₺\s*(\d[\d.]*)\s*,\s*(\d{2})", r"₺\1,\2", text)
    normalized = re.sub(r"(\d[\d.]*)\s*,\s*(\d{2})\s*₺", r"\1,\2₺", normalized)
    values: list[float] = []
    for match in PRICE_RE.finditer(normalized):
        whole = match.group(1) or match.group(3)
        cents = match.group(2) or match.group(4)
        if whole is None or cents is None:
            continue
        try:
            value = float(whole.replace(".", "") + "." + cents)
        except ValueError:
            continue
        if 0 < value < 1_000_000 and (not values or abs(values[-1] - value) > 0.001):
