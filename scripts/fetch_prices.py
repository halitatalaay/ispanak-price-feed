#!/usr/bin/env python3
"""Fetch publicly visible grocery prices from ordinary public product pages.

No login, CAPTCHA solving, private API calls, proxy rotation, or access-control
bypass is used. Each source is isolated: a failed page does not erase prices
successfully collected from the other sources.
"""
from __future__ import annotations

import json
import logging
import re
import sys
import time
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

import requests
from bs4 import BeautifulSoup

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data" / "prices.json"
TIMEOUT = 25
MAX_BYTES = 8 * 1024 * 1024
USER_AGENT = "IspanakPriceReader/1.0 (public product-page reader; contact: ispanak-app)"

logging.basicConfig(level=logging.INFO, format="%(levelname)s: %(message)s")
log = logging.getLogger("ispanak-prices")

# Sources are public pages visible without a customer account. Some retailers
# personalize stock/prices by region; the page's displayed region is retained.
SOURCES = [
    {
        "retailer": "BİM",
        "source_id": "bim_nohut_1kg",
        "url": "https://www.bim.com.tr/aktuel-urunler/nohut-1-12/aktuel.aspx",
        "product_key": "nohut_1kg",
        "target_terms": ["nohut", "1000 g"],
        "parser": "single_product",
        "region": None,
    },
    {
        "retailer": "ŞOK",
        "source_id": "sok_nohut_1kg",
        "url": "https://www.sokmarket.com.tr/anadolu-mutfagi-nohut-1-kg-p-9054",
        "product_key": "nohut_1kg",
        "target_terms": ["anadolu mutfağı nohut", "1 kg"],
        "parser": "single_product",
        "region": None,
    },
    {
        "retailer": "CarrefourSA",
        "source_id": "carrefour_nohut_1kg",
        "url": "https://www.carrefoursa.com/carrefour-nohut-1-kg-p-30464709",
        "product_key": "nohut_1kg",
        "target_terms": ["carrefour nohut", "1 kg"],
        "parser": "single_product",
        "region": "Sayfada seçili teslimat bölgesi; kaynak sayfada değişebilir",
    },
    {
        "retailer": "Migros",
        "source_id": "migroskop_reis_nohut_1kg",
        "url": "https://migroskop.migros.com.tr/migroskop",
        "product_key": "nohut_1kg",
        "target_terms": ["reis koçbaşı", "nohut 1 kg"],
        "parser": "near_keyword",
        "region": "Migroskop kampanya kataloğu; standart Sanal Market sepetiyle aynı olduğu varsayılmaz",
    },
    {
        "retailer": "Yemeksepeti / KOOP Market",
        "source_id": "yemeksepeti_koop_nohut_1kg",
        "url": "https://www.yemeksepeti.com/shop/z1xy/koop-market-z1xy/category/8b9cf634-8c29-465f-9bc0-d998c09d088c",
        "product_key": "nohut_1kg",
        "target_terms": ["tarım kredi anadolu nohut", "1 kg"],
        "parser": "near_keyword",
        "region": "Kaynak sayfadaki KOOP Market mağazası/bölgesi",
    },
]

# These sources were not found as stable, publicly readable product pages in
# the first pass. Do not manufacture prices for them.
NOT_CONFIGURED = [
    {"retailer": "A101", "reason": "Bu sürümde sabit, herkese açık ürün-fiyat sayfası doğrulanamadı."},
    {"retailer": "Getir", "reason": "Ürün/fiyat listesi teslimat adresi ve uygulama bağlamına göre sunuluyor."},
    {"retailer": "Trendyol Hızlı Market", "reason": "Market ve ürün fiyatı seçilen teslimat bölgesine bağlı; genel sayfa ürün sepeti fiyatı vermiyor."},
    {"retailer": "Yemeksepeti Market (diğer mağazalar)", "reason": "Her mağaza için ayrı, herkese açık mağaza ve kategori sayfası gerekir."},
]

PRICE_RE = re.compile(
    r"(?:₺\s*)?(\d{1,3}(?:\.\d{3})*|\d+)[,.]\s*(\d{2})\s*(?:₺|TL)"
    r"|(?:₺\s*)(\d{1,3}(?:\.\d{3})*|\d+)[,.]\s*(\d{2})",
    re.IGNORECASE,
)


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")


def parse_prices(text: str) -> list[float]:
    """Parse currency-marked amounts only; avoid mistaking weights/SKUs for price."""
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


def title_candidates(soup: BeautifulSoup, terms: list[str]):
    wanted = [t.casefold() for t in terms]
    for node in soup.find_all(["h1", "h2", "h3", "h4", "a", "span", "div"]):
        text = " ".join(node.get_text(" ", strip=True).split())
        low = text.casefold()
        if text and all(term in low for term in wanted):
            yield node


def nearest_product_text(soup: BeautifulSoup, terms: list[str], max_chars: int = 3500) -> str:
    for node in title_candidates(soup, terms):
        parent = node
        for _ in range(7):
            if parent is None:
                break
            text = " ".join(parent.get_text(" ", strip=True).split())
            low = text.casefold()
            if all(term in low for term in [t.casefold() for t in terms]) and parse_prices(text):
                if len(text) <= max_chars:
                    return text
            parent = parent.parent
    full = " ".join(soup.get_text(" ", strip=True).split())
    # Fallback: inspect a bounded window immediately after the first product name.
    first_term = terms[0].casefold()
    idx = full.casefold().find(first_term)
    if idx >= 0:
        return full[idx : idx + max_chars]
    raise ValueError("Aranan ürün adı sayfada bulunamadı.")


def extract_structured_product(soup: BeautifulSoup) -> tuple[str | None, list[float]]:
    """Prefer product JSON-LD/meta when a retailer exposes it in public HTML."""
    for script in soup.find_all("script", attrs={"type": "application/ld+json"}):
        raw = script.string or script.get_text()
        if not raw:
            continue
        try:
            payload = json.loads(raw)
        except (json.JSONDecodeError, TypeError):
            continue
        stack = payload if isinstance(payload, list) else [payload]
        while stack:
            obj = stack.pop()
            if isinstance(obj, dict):
                if isinstance(obj.get("@graph"), list):
                    stack.extend(obj["@graph"])
                offers = obj.get("offers")
                offer_list = offers if isinstance(offers, list) else [offers]
                prices = []
                for offer in offer_list:
                    if isinstance(offer, dict):
                        raw_price = offer.get("price") or offer.get("lowPrice")
                        try:
                            prices.append(float(str(raw_price).replace(",", ".")))
                        except (TypeError, ValueError):
                            pass
                if prices:
                    return str(obj.get("name") or "").strip() or None, prices
                stack.extend(v for v in obj.values() if isinstance(v, (dict, list)))
            elif isinstance(obj, list):
                stack.extend(obj)
    return None, []


def make_record(source: dict[str, Any], soup: BeautifulSoup) -> dict[str, Any]:
    structured_name, structured_prices = extract_structured_product(soup)
    if source["parser"] == "near_keyword":
        product_text = nearest_product_text(soup, source["target_terms"])
    else:
        product_text = nearest_product_text(soup, source["target_terms"])
    prices = structured_prices or parse_prices(product_text)
    if not prices:
        # Last fallback is limited to full page only for simple product detail pages.
        prices = parse_prices(" ".join(soup.get_text(" ", strip=True).split()))[:4]
    if not prices:
        raise ValueError("Sayfada ürünle ilişkilendirilebilen fiyat bulunamadı.")

    # The displayed page order can contain regular then discounted price.
    # Keep both; label the lower one as the displayed campaign price when both exist.
    unique = []
    for p in prices:
        if p not in unique:
            unique.append(p)
    regular = max(unique) if len(unique) > 1 else unique[0]
    displayed = min(unique) if len(unique) > 1 else unique[0]
    title = structured_name or source["target_terms"][0].title()
    text_lower = product_text.casefold()
    loyalty_price = None
    if "money'li" in text_lower or "moneyli" in text_lower or "money" in text_lower:
        loyalty_price = displayed
        regular = max(unique)

    return {
        "productKey": source["product_key"],
        "retailer": source["retailer"],
        "sourceId": source["source_id"],
        "name": title,
        "matchedName": " ".join(source["target_terms"]),
        "quantity": "1 kg",
        "regularPrice": round(regular, 2),
        "displayedPrice": round(displayed, 2),
        "loyaltyPrice": round(loyalty_price, 2) if loyalty_price is not None else None,
        "currency": "TRY",
        "region": source.get("region"),
        "observedAt": now_iso(),
        "sourceUrl": source["url"],
        "availability": "page_price_visible",
        "priceNote": "Fiyat sayfanın gösterdiği bölge/kampanya/üyelik koşullarına bağlı olabilir.",
    }


def load_previous() -> dict[str, Any]:
    if not OUT.exists():
        return {"schemaVersion": 1, "currency": "TRY", "updatedAt": None, "items": [], "sources": []}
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
            log.info("  -> %s TL (görünen fiyat)", record["displayedPrice"])
        except Exception as exc:  # keep other sources running
            log.warning("%s okunamadı: %s", source["retailer"], exc)
            old = previous_by_source.get(source["source_id"])
            if old:
                old = dict(old)
                old["availability"] = "stale_last_success"
                collected[source["source_id"]] = old
            source_status.append({"sourceId": source["source_id"], "retailer": source["retailer"], "status": "failed", "message": str(exc), "checkedAt": now_iso()})
        time.sleep(1.25)  # polite interval; no high-frequency polling

    if not collected:
        log.error("Hiçbir kaynak fiyat vermedi; mevcut JSON korunuyor.")
        return 1

    payload = {
        "schemaVersion": 2,
        "currency": "TRY",
        "updatedAt": now_iso(),
        "items": list(collected.values()),
        "sources": source_status,
        "notConfigured": NOT_CONFIGURED,
        "disclaimer": "Fiyatlar herkese açık ürün sayfalarından okunur; mağaza, bölge, kampanya ve üyelik koşullarına göre farklılık gösterebilir. availability=stale_last_success olan kayıtlar yeni fiyat değildir.",
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    temp = OUT.with_suffix(".json.tmp")
    temp.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temp.replace(OUT)
    success_count = sum(1 for s in source_status if s["status"] == "ok")
    log.info("Tamamlandı: %d/%d kaynak güncel; %d ürün kaydı.", success_count, len(SOURCES), len(payload["items"]))
    return 0 if success_count else 1


if __name__ == "__main__":
    raise SystemExit(main())
