#!/usr/bin/env python3
"""Ispanak public supermarket price feed updater.

Only publicly visible HTML product cards are read. A record is published as
current only when an exact product name, pack size and currency-labelled price
are found together in a small product-specific context. No login, CAPTCHA
solving, private API, proxy rotation or access-control bypass is used.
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
USER_AGENT = "IspanakPriceReader/2.0 (public product-card reader)"

logging.basicConfig(level=logging.INFO, format="%(levelname)s: %(message)s")
log = logging.getLogger("ispanak-prices")

# Keep source IDs stable only while the source remains the same. Old unreliable
# source IDs are deliberately retired so their stale prices are not carried on.
SOURCES: list[dict[str, Any]] = [
    # ŞOK: publicly visible product pages.
    {
        "retailer": "ŞOK", "source_id": "sok_nohut_1kg",
        "url": "https://www.sokmarket.com.tr/anadolu-mutfagi-nohut-1-kg-p-9054",
        "product_key": "nohut_1kg", "target_terms": ["anadolu mutfağı", "nohut"],
        "quantity_terms": ["1 kg", "1000 g", "1000gr"], "quantity": "1 kg",
        "region": "ŞOK ürün sayfası; mağaza stoğu ve teslimat koşulları değişebilir.",
    },
    {
        "retailer": "ŞOK", "source_id": "sok_kirmizi_mercimek_1kg",
        "url": "https://www.sokmarket.com.tr/anadolu-mutfagi-kirmizi-mercimek-1000-g-p-9055",
        "product_key": "kirmizi_mercimek_1kg", "target_terms": ["kırmızı mercimek"],
        "quantity_terms": ["1000 g", "1 kg"], "quantity": "1 kg",
        "region": "ŞOK ürün sayfası; mağaza stoğu ve teslimat koşulları değişebilir.",
    },
    {
        "retailer": "ŞOK", "source_id": "sok_pirinc_1kg",
        "url": "https://www.sokmarket.com.tr/anadolu-mutfagi-yerli-pilavlik-pirinc-1-kg-p-1366",
        "product_key": "pirinc_1kg", "target_terms": ["anadolu mutfağı", "pirinç"],
        "quantity_terms": ["1000 g", "1 kg"], "quantity": "1 kg",
        "region": "ŞOK ürün sayfası; mağaza stoğu ve teslimat koşulları değişebilir.",
    },
    {
        "retailer": "ŞOK", "source_id": "sok_makarna_500g",
        "url": "https://www.sokmarket.com.tr/filiz-makarna-spaghetti-500-g-p-4845",
        "product_key": "makarna_500g", "target_terms": ["filiz", "makarna", "spaghetti"],
        "quantity_terms": ["500 g", "500gr"], "quantity": "500 g",
        "region": "ŞOK ürün sayfası; mağaza stoğu ve teslimat koşulları değişebilir.",
    },
    {
        "retailer": "ŞOK", "source_id": "sok_yogurt_1500g",
        "url": "https://www.sokmarket.com.tr/mis-yogurt-tam-yagli-homojenize-1500-g-p-5902",
        "product_key": "yogurt_1500g", "target_terms": ["mis", "yoğurt"],
        "quantity_terms": ["1500 g", "1.5 kg", "1,5 kg"], "quantity": "1500 g",
        "region": "ŞOK ürün sayfası; mağaza stoğu ve teslimat koşulları değişebilir.",
    },

    # A101 Kapıda: public product/category pages, delivery area can affect stock and price.
    {
        "retailer": "A101", "source_id": "a101_ovadan_yerli_pilavlik_pirinc_1kg_v1",
        "url": "https://www.a101.com.tr/kapida/temel-gida/pirinc",
        "product_key": "pirinc_1kg", "target_terms": ["ovadan yerli pilavlık pirinç"],
        "quantity_terms": ["1 kg", "1000 g"], "quantity": "1 kg",
        "region": "A101 Kapıda; teslimat adresine ve mağaza stoğuna göre değişebilir.",
    },
    {
        "retailer": "A101", "source_id": "a101_filiz_ince_uzun_makarna_500g_v1",
        "url": "https://www.a101.com.tr/kapida/temel-gida/makarna",
        "product_key": "makarna_500g", "target_terms": ["filiz ince uzun makarna"],
        "quantity_terms": ["500 g", "500gr"], "quantity": "500 g",
        "region": "A101 Kapıda; teslimat adresine ve mağaza stoğuna göre değişebilir.",
    },
    {
        "retailer": "A101", "source_id": "a101_birsah_yogurt_1500g_v1",
        "url": "https://www.a101.com.tr/kapida/sut-urunleri-kahvaltilik/surulebilir-peynir",
        "product_key": "yogurt_1500g", "target_terms": ["birşah tam yağlı homojenize yoğurt"],
        "quantity_terms": ["1,5 kg", "1.5 kg", "1500 g"], "quantity": "1,5 kg",
        "region": "A101 Kapıda; teslimat adresine ve mağaza stoğuna göre değişebilir.",
    },

    # CarrefourSA: publicly visible category/product pages.
    {
        "retailer": "CarrefourSA", "source_id": "carrefour_category_nohut_1kg_v1",
        "url": "https://www.carrefoursa.com/nohut/c/1154",
        "product_key": "nohut_1kg", "target_terms": ["carrefour nohut"],
        "exclude_terms": ["yerli"], "quantity_terms": ["1 kg", "1000 g"], "quantity": "1 kg",
        "region": "CarrefourSA; seçili mağaza ve stok durumuna göre değişebilir.",
    },
    {
        "retailer": "CarrefourSA", "source_id": "carrefour_category_lentil_1kg_v1",
        "url": "https://www.carrefoursa.com/kirmizi-mercimek/c/1147",
        "product_key": "kirmizi_mercimek_1kg", "target_terms": ["carrefour kırmızı mercimek"],
        "exclude_terms": ["yerli"], "quantity_terms": ["1 kg", "1000 g"], "quantity": "1 kg",
        "region": "CarrefourSA; seçili mağaza ve stok durumuna göre değişebilir.",
    },
    {
        "retailer": "CarrefourSA", "source_id": "carrefour_category_rice_1kg_v1",
        "url": "https://www.carrefoursa.com/carrefour/pirinc/b/1134",
        "product_key": "pirinc_1kg", "target_terms": ["carrefour osmancık pirinç"],
        "quantity_terms": ["1 kg", "1000 g"], "quantity": "1 kg",
        "region": "CarrefourSA; seçili mağaza ve stok durumuna göre değişebilir.",
    },
    {
        "retailer": "CarrefourSA", "source_id": "carrefour_category_pasta_500g_v1",
        "url": "https://www.carrefoursa.com/carrefour/makarna/b/1123",
        "product_key": "makarna_500g", "target_terms": ["carrefour spagetti makarna"],
        "quantity_terms": ["500 g", "500gr"], "quantity": "500 g",
        "region": "CarrefourSA; seçili mağaza ve stok durumuna göre değişebilir.",
    },
    {
        "retailer": "CarrefourSA", "source_id": "carrefour_category_yogurt_1500g_v1",
        "url": "https://www.carrefoursa.com/carrefour/yogurt/b/1389",
        "product_key": "yogurt_1500g", "target_terms": ["carrefour tam yağlı yoğurt"],
        "quantity_terms": ["1,5 kg", "1.5 kg", "1500 g"], "quantity": "1,5 kg",
        "region": "CarrefourSA; seçili mağaza ve stok durumuna göre değişebilir.",
    },

    # Migros Sanal Market public product-search endpoint (NOT Migroskop).
    # Amounts returned by Migros are kuruş; exact pack size and in-sale status are required.
    {
        "connector": "migros_api", "retailer": "Migros Sanal Market",
        "source_id": "migros_sanal_nohut_1kg_v1", "query": "nohut",
        "product_key": "nohut_1kg", "target_terms": ["nohut"],
        "exclude_terms": ["leblebi", "nohut unu", "konserve", "haşlanmış", "haslanmis"],
        "expected_grams": 1000, "quantity": "1 kg",
        "region": "Migros Sanal Market ürün kataloğu; teslimat adresi ve seçili mağazaya göre stok/fiyat değişebilir.",
    },
    {
        "connector": "migros_api", "retailer": "Migros Sanal Market",
        "source_id": "migros_sanal_kirmizi_mercimek_1kg_v1", "query": "kırmızı mercimek",
        "product_key": "kirmizi_mercimek_1kg", "target_terms": ["kırmızı", "mercimek"],
        "exclude_terms": ["yeşil", "yesil", "çorba", "corba"],
        "expected_grams": 1000, "quantity": "1 kg",
        "region": "Migros Sanal Market ürün kataloğu; teslimat adresi ve seçili mağazaya göre stok/fiyat değişebilir.",
    },
    {
        "connector": "migros_api", "retailer": "Migros Sanal Market",
        "source_id": "migros_sanal_pirinc_1kg_v1", "query": "pirinç",
        "product_key": "pirinc_1kg", "target_terms": ["pirinç"],
        "exclude_terms": ["pirinç unu", "pirinç patlağı", "sütlaç"],
        "expected_grams": 1000, "quantity": "1 kg",
        "region": "Migros Sanal Market ürün kataloğu; teslimat adresi ve seçili mağazaya göre stok/fiyat değişebilir.",
    },
    {
        "connector": "migros_api", "retailer": "Migros Sanal Market",
        "source_id": "migros_sanal_makarna_500g_v1", "query": "makarna",
        "product_key": "makarna_500g", "target_terms": ["makarna"],
        "exclude_terms": ["erişte", "eriste", "lazanya", "noodle", "mantı", "manti"],
        "expected_grams": 500, "quantity": "500 g",
        "region": "Migros Sanal Market ürün kataloğu; teslimat adresi ve seçili mağazaya göre stok/fiyat değişebilir.",
    },
    {
        "connector": "migros_api", "retailer": "Migros Sanal Market",
        "source_id": "migros_sanal_yogurt_1500g_v1", "query": "yoğurt",
        "product_key": "yogurt_1500g", "target_terms": ["yoğurt"],
        "exclude_terms": ["süzme", "meyveli", "protein", "yoğurtlu", "yogurtlu"],
        "expected_grams": 1500, "quantity": "1500 g",
        "region": "Migros Sanal Market ürün kataloğu; teslimat adresi ve seçili mağazaya göre stok/fiyat değişebilir.",
    },

    # BİM products sold through the public Yemeksepeti BİM store page.
    # Page is currently the Istanbul store; other addresses may resolve differently.
    {
        "retailer": "BİM (Yemeksepeti)", "source_id": "yemeksepeti_bim_pirinc_1kg_v1",
        "url": "https://www.yemeksepeti.com/shop/i8wo/bim-i8wo",
        "product_key": "pirinc_1kg", "display_name": "Efsane Baldo Pirinç", "target_terms": ["efsane baldo"],
        "quantity_terms": ["1 kg", "1kg", "1000 g", "1000g"], "quantity": "1 kg",
        "reject_terms": ["tahmini", "estimated"],
        "region": "Yemeksepeti BİM İstanbul mağaza sayfası; adres, mağaza ve stok durumuna göre değişebilir.",
        "price_note": "BİM ürün fiyatı Yemeksepeti mağaza sayfasından okundu; tahmini fiyatlar hariç tutulur.",
    },
    {
        "retailer": "BİM (Yemeksepeti)", "source_id": "yemeksepeti_bim_makarna_500g_v1",
        "url": "https://www.yemeksepeti.com/shop/i8wo/bim-i8wo",
        "product_key": "makarna_500g", "display_name": "Filiz Spagetti Makarna", "target_terms": ["filiz"],
        "any_target_terms": ["spagetti", "spaghetti"],
        "quantity_terms": ["500 g", "500g"], "quantity": "500 g",
        "reject_terms": ["tahmini", "estimated"],
        "region": "Yemeksepeti BİM İstanbul mağaza sayfası; adres, mağaza ve stok durumuna göre değişebilir.",
        "price_note": "BİM ürün fiyatı Yemeksepeti mağaza sayfasından okundu; tahmini fiyatlar hariç tutulur.",
    },
    {
        "retailer": "BİM (Yemeksepeti)", "source_id": "yemeksepeti_bim_yogurt_1500g_v1",
        "url": "https://www.yemeksepeti.com/shop/i8wo/bim-i8wo",
        "product_key": "yogurt_1500g", "display_name": "Dost Homojenize Yoğurt", "target_terms": ["dost", "yoğurt"],
        "quantity_terms": ["1.5 kg", "1,5 kg", "1500 g"], "quantity": "1,5 kg",
        "reject_terms": ["tahmini", "estimated"],
        "region": "Yemeksepeti BİM İstanbul mağaza sayfası; adres, mağaza ve stok durumuna göre değişebilir.",
        "price_note": "BİM ürün fiyatı Yemeksepeti mağaza sayfasından okundu; tahmini fiyatlar hariç tutulur.",
    },
]

NOT_CONFIGURED = [
    {"retailer": "Migroskop", "reason": "Bu karşılaştırmada kullanılmıyor; istenen kaynak normal Migros Sanal Market fiyatıdır."},
    {"retailer": "Yemeksepeti Market (BİM dışındaki mağazalar)", "reason": "Bu sürümde yalnızca herkese açık BİM mağaza sayfası kaynak olarak kullanılır."},
    {"retailer": "Getir", "reason": "Ürün ve fiyat listesi teslimat adresine/uygulama oturumuna bağlı; herkese açık sabit fiyatlı ürün sayfası doğrulanmadı."},
    {"retailer": "Trendyol Go", "reason": "Market ve fiyat listesi teslimat bölgesine bağlı; herkese açık kararlı ürün-fiyat sayfası doğrulanmadı."},
]

# Amounts must carry a currency marker; bare numbers (weights, IDs, counts)
# are intentionally ignored. Supports both decimal and integer prices.
AMOUNT = r"(?:\d{1,3}(?:\.\d{3})+|\d+)(?:,\d{2}|\.\d{2})?"
PRICE_RE = re.compile(
    rf"(?:₺|TL)\s*({AMOUNT})|({AMOUNT})\s*(?:₺|TL)", re.IGNORECASE
)
PROMO_RE = re.compile(
    r"indirim|kampanya|money|yerine|önce|once|eski fiyat|liste fiyat|sepette|%|kart|save|savings",
    re.IGNORECASE,
)


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")


def normalize_text(value: str) -> str:
    value = value.casefold().replace("ı", "i")
    value = unicodedata.normalize("NFKD", value)
    value = "".join(ch for ch in value if not unicodedata.combining(ch))
    return " ".join(value.split())


def _to_float(raw: str) -> float | None:
    raw = raw.strip().replace(" ", "")
    if "," in raw:
        raw = raw.replace(".", "").replace(",", ".")
    elif raw.count(".") > 1:
        raw = raw.replace(".", "")
    elif "." in raw and len(raw.rsplit(".", 1)[-1]) == 3:
        raw = raw.replace(".", "")
    try:
        value = float(raw)
    except ValueError:
        return None
    if 0 < value < 1_000_000:
        return round(value, 2)
    return None


def parse_prices(text: str) -> list[float]:
    """Return product prices, excluding separate savings amounts like 'Save 5 TL'."""
    normalized = re.sub(r"(\d)\s*,\s*(\d{2})", r"\1,\2", text)
    # Yemeksepeti can show a saving amount as another currency-labelled number.
    # That amount is not a product price and must not be mistaken for one.
    savings_pattern = rf"(?:you\s+save|save|savings|tasarruf(?:unuz)?|kazanc(?:iniz)?)\s*:?\s*(?:₺\s*)?{AMOUNT}\s*(?:₺|TL)?"
    normalized = re.sub(savings_pattern, " ", normalized, flags=re.IGNORECASE)
    values: list[float] = []
    for match in PRICE_RE.finditer(normalized):
        raw = match.group(1) or match.group(2)
        value = _to_float(raw) if raw else None
        if value is not None and (not values or abs(values[-1] - value) > 0.001):
            values.append(value)
    return values


def has_target_terms(text: str, source: dict[str, Any]) -> bool:
    normalized = normalize_text(text)
    if not all(normalize_text(term) in normalized for term in source.get("target_terms", [])):
        return False
    any_terms = source.get("any_target_terms", [])
    if any_terms and not any(normalize_text(term) in normalized for term in any_terms):
        return False
    if any(normalize_text(term) in normalized for term in source.get("exclude_terms", [])):
        return False
    return True


def has_required_terms(text: str, source: dict[str, Any]) -> bool:
    if not has_target_terms(text, source):
        return False
    normalized = normalize_text(text)
    quantity_terms = source.get("quantity_terms", [])
    return not quantity_terms or any(normalize_text(term) in normalized for term in quantity_terms)


def fetch_html(url: str) -> str:
    parsed = urlparse(url)
    if parsed.scheme != "https" or not parsed.netloc:
        raise ValueError("Kaynak URL HTTPS olmalı.")
    headers = {
        "User-Agent": USER_AGENT,
        "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
        "Accept-Language": "tr-TR,tr;q=0.9,en;q=0.5",
    }
    response = requests.get(url, headers=headers, timeout=TIMEOUT, allow_redirects=True)
    response.raise_for_status()
    content_type = response.headers.get("Content-Type", "").lower()
    if "html" not in content_type and "text" not in content_type:
        raise ValueError(f"HTML sayfası bekleniyordu; Content-Type={content_type!r}")
    if len(response.content) > MAX_BYTES:
        raise ValueError("Kaynak sayfa 8 MB sınırını aşıyor.")
    response.encoding = response.apparent_encoding or response.encoding
    return response.text


def iter_json_objects(payload: Any) -> Iterator[dict[str, Any]]:
    stack = [payload]
    while stack:
        obj = stack.pop()
        if isinstance(obj, dict):
            yield obj
            stack.extend(v for v in obj.values() if isinstance(v, (dict, list)))
        elif isinstance(obj, list):
            stack.extend(obj)


def extract_structured_product(soup: BeautifulSoup, source: dict[str, Any]) -> tuple[str | None, list[float]]:
    """Use Product JSON-LD only when its name matches the exact product target."""
    for script in soup.find_all("script", attrs={"type": "application/ld+json"}):
        raw = script.string or script.get_text()
        if not raw:
            continue
        try:
            payload = json.loads(raw)
        except (json.JSONDecodeError, TypeError):
            continue
        for obj in iter_json_objects(payload):
            name = str(obj.get("name") or "").strip()
            if not name or not has_required_terms(name, source):
                continue
            offers = obj.get("offers")
            offer_list = offers if isinstance(offers, list) else [offers]
            prices: list[float] = []
            for offer in offer_list:
                if not isinstance(offer, dict):
                    continue
                raw_price = offer.get("price") or offer.get("lowPrice")
                price = _to_float(str(raw_price).replace(",", ".")) if raw_price is not None else None
                if price is not None:
                    prices.append(price)
            if prices:
                return name, list(dict.fromkeys(prices))
    return None, []


def nearest_product_text(soup: BeautifulSoup, source: dict[str, Any]) -> str:
    """Choose the smallest matching product-card context that contains a price.

    This avoids the previous page-wide ancestor behaviour, which could collect
    many unrelated prices from a whole category or campaign page.
    """
    selectors = ["h1", "h2", "h3", "h4", "a", "strong", "b", "span", "li", "div"]
    candidates: dict[str, int] = {}
    for node in soup.find_all(selectors):
        node_text = " ".join(node.get_text(" ", strip=True).split())
        if not node_text or len(node_text) > MAX_PRODUCT_CONTEXT_CHARS:
            continue
        normalized_node = normalize_text(node_text)
        if any(normalize_text(term) in normalized_node for term in source.get("reject_terms", [])):
            continue
        if not has_target_terms(node_text, source):
            continue
        parent = node
        for _ in range(8):
            if parent is None:
                break
            text = " ".join(parent.get_text(" ", strip=True).split())
            normalized_parent = normalize_text(text)
            rejected = any(normalize_text(term) in normalized_parent for term in source.get("reject_terms", []))
            if not rejected and len(text) <= MAX_PRODUCT_CONTEXT_CHARS and has_required_terms(text, source):
                prices = parse_prices(text)
                if prices:
                    candidates[text] = len(text)
            parent = parent.parent

    if not candidates:
        raise ValueError("Ürün adı, paket miktarı ve fiyat aynı ürün kartında doğrulanamadı.")

    ordered = sorted(candidates, key=lambda value: (candidates[value], value))
    shortest_len = candidates[ordered[0]]
    shortest = [value for value in ordered if candidates[value] == shortest_len]
    price_signatures = {tuple(parse_prices(value)) for value in shortest}
    if len(price_signatures) > 1:
        raise ValueError("Aynı ürün adı ve gramajı için birden fazla farklı ürün kartı bulundu; otomatik seçim yapılmadı.")
    return shortest[0]


def interpret_prices(prices: list[float], product_text: str) -> tuple[float, float, float | None]:
    unique = list(dict.fromkeys(round(p, 2) for p in prices))
    if not unique:
        raise ValueError("Eşleşen ürün bölümünde fiyat bulunamadı.")
    if len(unique) > 2:
        raise ValueError(f"Aynı ürün kartında {len(unique)} farklı fiyat bulundu; otomatik seçim güvenli değil.")
    if len(unique) == 1:
        return unique[0], unique[0], None

    regular, displayed = max(unique), min(unique)
    ratio = regular / displayed if displayed else float("inf")
    if ratio > 2.5:
        raise ValueError(f"Normal/indirimli fiyat arasında olağandışı fark var ({regular:.2f}/{displayed:.2f}); inceleme gerekiyor.")
    if not PROMO_RE.search(product_text):
        raise ValueError("İki fiyat bulundu ancak indirim/üyelik etiketi doğrulanamadı; otomatik yayınlanmadı.")
    loyalty = displayed if re.search(r"money|kart|üyelik|uyelik", product_text, re.I) else None
    return regular, displayed, loyalty


def make_record(source: dict[str, Any], soup: BeautifulSoup) -> dict[str, Any]:
    structured_name, structured_prices = extract_structured_product(soup, source)
    try:
        product_text = nearest_product_text(soup, source)
    except ValueError:
        if not (structured_name and structured_prices):
            raise
        product_text = structured_name
    prices = structured_prices or parse_prices(product_text)
    regular, displayed, loyalty = interpret_prices(prices, product_text)
    title = structured_name or source.get("display_name") or source["target_terms"][0].title()
    return {
        "productKey": source["product_key"],
        "retailer": source["retailer"],
        "sourceId": source["source_id"],
        "name": title,
        "matchedName": " ".join(source["target_terms"]),
        "quantity": source.get("quantity", "1 kg"),
        "regularPrice": round(regular, 2),
        "displayedPrice": round(displayed, 2),
        "loyaltyPrice": round(loyalty, 2) if loyalty is not None else None,
        "currency": "TRY",
        "region": source.get("region"),
        "observedAt": now_iso(),
        "sourceUrl": source["url"],
        "availability": "page_price_visible",
        "priceNote": source.get("price_note", "Fiyat herkese açık ürün kartından okundu; mağaza, bölge, stok ve kampanya koşulları değişebilir."),
    }



MIGROS_SEARCH_URL = "https://www.migros.com.tr/rest/search/screens/products"


def fetch_migros_search(query: str) -> tuple[list[dict[str, Any]], str]:
    """Read Migros Sanal Market's public website product-search response."""
    headers = {
        "User-Agent": "Mozilla/5.0 (compatible; IspanakPriceReader/2.1)",
        "Accept": "application/json, text/plain, */*",
        "Accept-Language": "tr-TR,tr;q=0.9,en;q=0.5",
        "Referer": "https://www.migros.com.tr/",
    }
    response = requests.get(
        MIGROS_SEARCH_URL,
        params={"q": query, "page": 1, "size": 30},
        headers=headers,
        timeout=TIMEOUT,
    )
    response.raise_for_status()
    if len(response.content) > MAX_BYTES:
        raise ValueError("Migros arama yanıtı 8 MB sınırını aşıyor.")
    try:
        payload = response.json()
    except ValueError as exc:
        raise ValueError("Migros Sanal Market JSON yanıtı döndürmedi.") from exc
    if not isinstance(payload, dict) or payload.get("successful") is False:
        raise ValueError("Migros Sanal Market arama isteği başarılı değil.")
    data = payload.get("data") or {}
    search_info = data.get("searchInfo") if isinstance(data, dict) else None
    products = search_info.get("storeProductInfos") if isinstance(search_info, dict) else None
    if not isinstance(products, list):
        raise ValueError("Migros yanıtında storeProductInfos ürün listesi bulunamadı.")
    from urllib.parse import urlencode
    source_url = MIGROS_SEARCH_URL + "?" + urlencode({"q": query, "page": 1, "size": 30})
    return [item for item in products if isinstance(item, dict)], source_url


def _migros_badge_names(product: dict[str, Any]) -> set[str]:
    names: set[str] = set()
    for badge in product.get("badges", []) if isinstance(product.get("badges"), list) else []:
        if isinstance(badge, dict) and badge.get("name"):
            names.add(normalize_text(str(badge["name"])))
        elif isinstance(badge, str):
            names.add(normalize_text(badge))
    return names


def _measure_grams(name: str, product: dict[str, Any]) -> int | None:
    """Return mass in grams from the visible pack name or Migros unit metadata."""
    match = re.search(r"(?<![\w])([0-9]+(?:[.,][0-9]+)?)\s*(kg|kilogram|g|gr|gram)\b", name, re.IGNORECASE)
    if match:
        amount = float(match.group(1).replace(",", "."))
        unit = normalize_text(match.group(2))
        return int(round(amount * (1000 if unit in {"kg", "kilogram"} else 1)))

    unit = str(product.get("unit") or "").upper()
    amount = product.get("unitAmount")
    if unit == "GRAM" and isinstance(amount, (int, float)) and amount > 0:
        return int(round(float(amount)))
    return None


def _migros_kurus(value: Any) -> float | None:
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    amount = float(value) / 100.0
    if amount <= 0 or amount > 1_000_000:
        return None
    return round(amount, 2)


def make_migros_record(source: dict[str, Any]) -> dict[str, Any]:
    products, source_url = fetch_migros_search(str(source["query"]))
    candidates: list[tuple[float, str, dict[str, Any]]] = []
    for product in products:
        name = str(product.get("name") or "").strip()
        if not name or not has_target_terms(name, source):
            continue
        if str(product.get("status") or "").upper() != "IN_SALE":
            continue
        # The requested source is ordinary Sanal Market, not Migroskop catalogue stock.
        if "migroskop" in _migros_badge_names(product):
            continue
        if _measure_grams(name, product) != int(source["expected_grams"]):
            continue
        displayed = _migros_kurus(product.get("shownPrice"))
        regular = _migros_kurus(product.get("regularPrice"))
        if displayed is None:
            continue
        if regular is None:
            regular = displayed
        candidates.append((displayed, name, product))

    if not candidates:
        raise ValueError(
            f"Migros Sanal Market aramasında {source['quantity']} paketli, stokta olan ve Migroskop olmayan uygun ürün bulunamadı."
        )

    # Choose the lowest current price among exact-size, in-stock catalogue products.
    candidates.sort(key=lambda row: (row[0], normalize_text(row[1])))
    displayed, name, product = candidates[0]
    regular = _migros_kurus(product.get("regularPrice")) or displayed
    discount_rate = product.get("discountRate")
    note_parts = [
        "Migros Sanal Market aramasında stokta görünen aynı gramajlı ürünler içinden en düşük gösterilen fiyat.",
        "Teslimat adresi ve seçili mağazaya göre stok/fiyat değişebilir.",
    ]
    if isinstance(discount_rate, (int, float)) and discount_rate > 0:
        note_parts.append(f"Migros sayfasında %{int(discount_rate)} indirim etiketi var.")
    return {
        "productKey": source["product_key"],
        "retailer": source["retailer"],
        "sourceId": source["source_id"],
        "name": name,
        "matchedName": " ".join(source.get("target_terms", [])),
        "quantity": source["quantity"],
        "regularPrice": round(regular, 2),
        "displayedPrice": round(displayed, 2),
        "loyaltyPrice": None,
        "currency": "TRY",
        "region": source["region"],
        "observedAt": now_iso(),
        "sourceUrl": source_url,
        "availability": "page_price_visible",
        "priceNote": " ".join(note_parts),
    }

def load_previous() -> dict[str, Any]:
    if not OUT.exists():
        return {"schemaVersion": 2, "currency": "TRY", "updatedAt": None, "items": [], "sources": []}
    try:
        value = json.loads(OUT.read_text(encoding="utf-8"))
        if isinstance(value, dict) and isinstance(value.get("items"), list):
            return value
    except (OSError, json.JSONDecodeError):
        pass
    raise RuntimeError("Önceki prices.json okunamadı; bozuk dosyanın üzerine yazılmadı.")


def main() -> int:
    previous = load_previous()
    previous_by_source = {
        item.get("sourceId"): item
        for item in previous.get("items", [])
        if isinstance(item, dict) and item.get("sourceId")
    }
    collected: dict[str, dict[str, Any]] = {}
    source_status: list[dict[str, Any]] = []
    html_cache: dict[str, str] = {}
    fetch_errors: dict[str, str] = {}

    for source in SOURCES:
        source_id = source["source_id"]
        connector = source.get("connector", "html")
        url = source.get("url")
        is_new_url = connector == "html" and bool(url) and url not in html_cache and url not in fetch_errors
        log.info("%s kaynağı okunuyor: %s", source["retailer"], source.get("query") or url)
        try:
            if connector == "migros_api":
                record = make_migros_record(source)
            else:
                if url in fetch_errors:
                    raise ValueError(fetch_errors[url])
                if url not in html_cache:
                    try:
                        html_cache[url] = fetch_html(url)
                    except Exception as fetch_exc:
                        fetch_errors[url] = str(fetch_exc)
                        raise
                soup = BeautifulSoup(html_cache[url], "html.parser")
                record = make_record(source, soup)
            collected[source_id] = record
            source_status.append({"sourceId": source_id, "retailer": source["retailer"], "status": "ok", "checkedAt": record["observedAt"]})
            log.info("  -> %.2f TL (%s)", record["displayedPrice"], record["quantity"])
        except Exception as exc:
            log.warning("%s güncel fiyat olarak doğrulanamadı: %s", source["retailer"], exc)
            old = previous_by_source.get(source_id)
            if old:
                old = dict(old)
                old["availability"] = "stale_last_success"
                collected[source_id] = old
            source_status.append({"sourceId": source_id, "retailer": source["retailer"], "status": "failed", "message": str(exc), "checkedAt": now_iso()})
        if connector == "migros_api" or is_new_url:
            time.sleep(1.0)

    payload = {
        "schemaVersion": 2,
        "currency": "TRY",
        "updatedAt": now_iso(),
        "items": list(collected.values()),
        "sources": source_status,
        "notConfigured": NOT_CONFIGURED,
        "disclaimer": (
            "Yalnızca ürün adı, paket miktarı ve fiyatı aynı ürün kaydında doğrulanan kayıtlar güncel sayılır. "
            "availability=stale_last_success kayıtları eski fiyatlardır ve güncel karşılaştırmaya katılmamalıdır. "
            "Migros satırı normal Migros Sanal Market ürün aramasından gelir; Migroskop ürünleri hariç tutulur. "
            "BİM satırları Yemeksepeti içindeki BİM mağaza sayfasından gelir; tahmini fiyatlar hariç tutulur. "
            "Teslimat adresi, mağaza stoğu ve kampanya koşulları fiyatı değiştirebilir."
        ),
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    temp = OUT.with_suffix(".json.tmp")
    temp.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temp.replace(OUT)
    ok_count = sum(1 for item in source_status if item["status"] == "ok")
    log.info("Tamamlandı: %d/%d kaynak doğrulandı; %d kayıt.", ok_count, len(SOURCES), len(payload["items"]))
    return 0 if ok_count > 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
