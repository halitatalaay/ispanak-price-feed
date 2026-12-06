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

# Initial multi-product coverage: chickpeas, red lentils, rice, pasta and yogurt.
# Add new products only with product-specific public URLs and exact package sizes.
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
        "quantity": "1 kg",
        "parser": "product_context",
        "region": "Mağaza ve teslimat bölgesine göre değişebilir.",
    },
    # İlk genişletme: ŞOK'un ürün bazlı herkese açık sayfaları.
    # Her kayıt yalnızca kendi ürün başlığı + paket miktarı + fiyatı aynı
    # ürün bağlamında bulunursa güncel olarak yayınlanır.
    {
        "retailer": "ŞOK",
        "source_id": "sok_kirmizi_mercimek_1kg",
        "url": "https://www.sokmarket.com.tr/anadolu-mutfagi-kirmizi-mercimek-1000-g-p-9055",
        "product_key": "kirmizi_mercimek_1kg",
        "target_terms": ["kırmızı mercimek"],
        "quantity_terms": ["1000 g", "1 kg"],
        "quantity": "1 kg",
        "parser": "product_context",
        "region": None,
    },
    {
        "retailer": "ŞOK",
        "source_id": "sok_pirinc_1kg",
        "url": "https://www.sokmarket.com.tr/anadolu-mutfagi-yerli-pilavlik-pirinc-1-kg-p-1366",
        "product_key": "pirinc_1kg",
        "target_terms": ["anadolu mutfağı", "pirinç"],
        "quantity_terms": ["1000 g", "1 kg"],
        "quantity": "1 kg",
        "parser": "product_context",
        "region": None,
    },
    {
        "retailer": "ŞOK",
        "source_id": "sok_makarna_500g",
        "url": "https://www.sokmarket.com.tr/filiz-makarna-spaghetti-500-g-p-4845",
        "product_key": "makarna_500g",
        "target_terms": ["filiz", "makarna", "spaghetti"],
        "quantity_terms": ["500 g", "500gr"],
        "quantity": "500 g",
        "parser": "product_context",
        "region": None,
    },
    {
        "retailer": "ŞOK",
        "source_id": "sok_yogurt_1500g",
        "url": "https://www.sokmarket.com.tr/mis-yogurt-tam-yagli-homojenize-1500-g-p-5902",
        "product_key": "yogurt_1500g",
        "target_terms": ["mis", "yoğurt"],
        "quantity_terms": ["1500 g", "1.5 kg", "1,5 kg"],
        "quantity": "1500 g",
        "parser": "product_context",
        "region": None,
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
            values.append(round(value, 2))
    return values


def has_required_terms(text: str, source: dict[str, Any]) -> bool:
    normalized = normalize_text(text)
    if not all(normalize_text(term) in normalized for term in source["target_terms"]):
        return False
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
    """Use JSON-LD only when its product name matches this exact target."""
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
                try:
                    price = float(str(raw_price).replace(",", "."))
                except (TypeError, ValueError):
                    continue
                if 0 < price < 1_000_000:
                    prices.append(round(price, 2))
            if prices:
                return name, list(dict.fromkeys(prices))
    return None, []


def nearest_product_text(soup: BeautifulSoup, source: dict[str, Any]) -> str:
    """Find a short ancestor around a matching product title and its price."""
    selectors = ["h1", "h2", "h3", "h4", "a", "span", "div"]
    for node in soup.find_all(selectors):
        node_text = " ".join(node.get_text(" ", strip=True).split())
        if not node_text or not has_required_terms(node_text, source):
            continue
        parent = node
        for _ in range(6):
            if parent is None:
                break
            text = " ".join(parent.get_text(" ", strip=True).split())
            if len(text) <= MAX_PRODUCT_CONTEXT_CHARS and has_required_terms(text, source):
                if parse_prices(text):
                    return text
            parent = parent.parent
    raise ValueError("Ürün adı, 1 kg bilgisi ve fiyat aynı ürün bölümünde doğrulanamadı; sayfa geneli fiyatı kullanılmadı.")


def interpret_prices(prices: list[float], product_text: str) -> tuple[float, float, float | None]:
    unique = list(dict.fromkeys(round(p, 2) for p in prices))
    if not unique:
        raise ValueError("Eşleşen ürün bölümünde fiyat bulunamadı.")
    if len(unique) > 2:
        raise ValueError(f"Aynı ürün alanında {len(unique)} farklı fiyat bulundu; otomatik seçim güvenli değil.")
    if len(unique) == 1:
        return unique[0], unique[0], None

    regular, displayed = max(unique), min(unique)
    ratio = regular / displayed if displayed else float("inf")
    if ratio > 2.5:
        raise ValueError(f"Normal/indirimli fiyat arasında olağandışı fark var ({regular:.2f}/{displayed:.2f}); inceleme gerekiyor.")
    if not PROMO_RE.search(product_text):
        raise ValueError("İki fiyat bulundu ancak indirim/üyelik etiketi doğrulanamadı; fiyat otomatik yayınlanmadı.")
    loyalty = displayed if re.search(r"money", product_text, re.I) else None
    return regular, displayed, loyalty


def make_record(source: dict[str, Any], soup: BeautifulSoup) -> dict[str, Any]:
    structured_name, structured_prices = extract_structured_product(soup, source)
    product_text = nearest_product_text(soup, source)
    prices = structured_prices or parse_prices(product_text)
    regular, displayed, loyalty = interpret_prices(prices, product_text)
    title = structured_name or source["target_terms"][0].title()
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
        "priceNote": "Fiyat eşleşen ürün bölümünden okundu; bölge, kampanya ve üyelik koşulları değişebilir.",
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
    previous_by_source = {item.get("sourceId"): item for item in previous.get("items", []) if isinstance(item, dict)}
    collected: dict[str, dict[str, Any]] = {}
    source_status: list[dict[str, Any]] = []

    for source in SOURCES:
        log.info("%s kaynağı okunuyor: %s", source["retailer"], source["url"])
        try:
            html = fetch_html(source["url"])
            soup = BeautifulSoup(html, "html.parser")
            record = make_record(source, soup)
            collected[source["source_id"]] = record
            source_status.append({"sourceId": source["source_id"], "retailer": source["retailer"], "status": "ok", "checkedAt": record["observedAt"]})
            log.info("  -> %.2f TL (ürün bölümünde doğrulandı)", record["displayedPrice"])
        except Exception as exc:
            log.warning("%s güncel fiyat olarak doğrulanamadı: %s", source["retailer"], exc)
            old = previous_by_source.get(source["source_id"])
            if old:
                old = dict(old)
                old["availability"] = "stale_last_success"
                collected[source["source_id"]] = old
            source_status.append({"sourceId": source["source_id"], "retailer": source["retailer"], "status": "failed", "message": str(exc), "checkedAt": now_iso()})
        time.sleep(1.25)

    if not collected:
        log.error("Hiçbir kaynakta kayıt yok; mevcut JSON korunuyor.")
        return 1

    payload = {
        "schemaVersion": 2,
        "currency": "TRY",
        "updatedAt": now_iso(),
        "items": list(collected.values()),
        "sources": source_status,
        "notConfigured": NOT_CONFIGURED,
        "disclaimer": "Yalnızca ürün adı, miktarı ve fiyatı aynı ürün bölümünde doğrulanan kayıtlar güncel sayılır. availability=stale_last_success olan kayıtlar eski fiyatlardır.",
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    temp = OUT.with_suffix(".json.tmp")
    temp.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temp.replace(OUT)
    ok_count = sum(1 for item in source_status if item["status"] == "ok")
    log.info("Tamamlandı: %d/%d kaynak doğrulandı; %d kayıt.", ok_count, len(SOURCES), len(payload["items"]))
    # A successful run can legitimately have partial source failures.
    return 0 if ok_count > 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
