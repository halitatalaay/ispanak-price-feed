#!/usr/bin/env python3
"""Neredeucuz public market-reference price importer for ıspanak.

Reads the public /fiyat catalogue and linked /market/{retailer}/{product}
pages. It does not call the upstream Market Fiyatı service directly and does
not attempt to bypass login, CAPTCHA, bot checks, or other access controls.
Only package price + exact product name + package size + source update date
found together on a retailer-specific Neredeucuz page are published.
"""
from __future__ import annotations

import json
import logging
import re
import time
import unicodedata
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, time as dt_time, timedelta, timezone
from pathlib import Path
from typing import Any
from urllib.parse import unquote, urljoin, urlparse
from zoneinfo import ZoneInfo

import requests
from bs4 import BeautifulSoup
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data" / "prices.json"
BASE_URL = "https://neredeucuz.com.tr"
CATALOG_URL = f"{BASE_URL}/fiyat"
TIMEOUT = 25
MAX_BYTES = 5 * 1024 * 1024
REQUEST_DELAY_SECONDS = 0.22
MAX_PRODUCT_PAGES = 1000
MAX_RETAILER_PAGES = 7000
FRESH_DAYS = 3
USER_AGENT = (
    "IspanakPriceReader/2.0 "
    "(public Neredeucuz product-page importer; "
    "https://github.com/halitatalaay/ispanak-price-feed)"
)

logging.basicConfig(level=logging.INFO, format="%(levelname)s: %(message)s")
log = logging.getLogger("ispanak-neredeucuz")

RETAILERS: dict[str, str] = {
    "bim": "BİM",
    "a101": "A101",
    "sok": "ŞOK",
    "migros": "Migros",
    "carrefoursa": "CarrefourSA",
    "hakmar": "Hakmar",
    "tarim-kredi": "Tarım Kredi",
}

# Keep the five keys already used by the Flutter shopping-basket resolver.
PRODUCT_KEY_OVERRIDES: dict[str, str] = {
    "nohut": "nohut_1kg",
    "pirinc": "pirinc_1kg",
    "makarna": "makarna_500g",
    "mercimek": "kirmizi_mercimek_1kg",
    "yogurt": "yogurt_1500g",
}

PRICE_NUMBER = r"(?:\d{1,3}(?:\.\d{3})*|\d+),\d{2}"
PACKAGE_LINE_RE = re.compile(
    rf"paket\s*[:：]?\s*₺\s*(?P<price>{PRICE_NUMBER})\s*[·•]\s*(?P<name>.+?)"
    r"(?=\s+son\s+güncelleme\s*:|$)",
    re.IGNORECASE,
)
DATE_RE = re.compile(r"son\s+güncelleme\s*:?\s*(\d{2}\.\d{2}\.\d{4})", re.I)
UNIT_PRICE_RE = re.compile(rf"₺\s*({PRICE_NUMBER})\s*/\s*(kg|l|lt)\b", re.I)
QUANTITY_MULTI_RE = re.compile(
    r"(?P<count>\d+)\s*[x×]\s*(?P<amount>\d+(?:[.,]\d+)?)\s*"
    r"(?P<unit>kg|kilogram|gr|g|gram|lt|l|litre|liter|ml|adet)\b",
    re.I,
)
QUANTITY_RE = re.compile(
    r"(?P<amount>\d+(?:[.,]\d+)?)\s*"
    r"(?P<unit>kg|kilogram|gr|g|gram|lt|l|litre|liter|ml|adet)\b",
    re.I,
)
LOOSE_COUNT_RE = re.compile(r"(?P<count>\d+)\s*[’']?\s*(?:lu|lı|li|lü)\b", re.I)


def now_utc() -> datetime:
    return datetime.now(timezone.utc)


def now_iso() -> str:
    return now_utc().isoformat(timespec="seconds").replace("+00:00", "Z")


def normalize_text(value: str) -> str:
    value = value.casefold().replace("ı", "i")
    value = unicodedata.normalize("NFKD", value)
    return "".join(ch for ch in value if not unicodedata.combining(ch))


def parse_turkish_price(value: str) -> float:
    cleaned = value.strip().replace("₺", "").replace("TL", "").replace(" ", "")
    if not re.fullmatch(PRICE_NUMBER, cleaned):
        raise ValueError(f"Geçersiz TL fiyatı: {value!r}")
    number = float(cleaned.replace(".", "").replace(",", "."))
    if not 0 < number < 1_000_000:
        raise ValueError("Fiyat mantıklı aralığın dışında.")
    return round(number, 2)


def canonical_product_key(slug: str) -> str:
    decoded = unquote(slug).strip("/").lower()
    return PRODUCT_KEY_OVERRIDES.get(decoded, decoded.replace("-", "_"))


def quantity_from_name(name: str) -> str | None:
    multi = QUANTITY_MULTI_RE.search(name)
    if multi:
        count = int(multi.group("count"))
        amount = float(multi.group("amount").replace(",", ".")) * count
        unit = multi.group("unit").lower()
        return format_quantity(amount, unit)

    match = QUANTITY_RE.search(name)
    if match:
        amount = float(match.group("amount").replace(",", "."))
        unit = match.group("unit").lower()
        return format_quantity(amount, unit)

    count = LOOSE_COUNT_RE.search(name)
    if count:
        return f"{int(count.group('count'))} adet"
    return None


def format_quantity(amount: float, raw_unit: str) -> str:
    unit = raw_unit.lower()
    if unit in {"kg", "kilogram"}:
        unit = "kg"
    elif unit in {"g", "gr", "gram"}:
        unit = "g"
    elif unit in {"l", "lt", "litre", "liter"}:
        unit = "l"
    elif unit == "ml":
        unit = "ml"
    elif unit == "adet":
        unit = "adet"
    formatted = str(int(amount)) if amount.is_integer() else str(amount).replace(".", ",")
    return f"{formatted} {unit}"


def site_date_to_utc(value: str) -> datetime:
    day = datetime.strptime(value, "%d.%m.%Y").date()
    try:
        local_zone = ZoneInfo("Europe/Istanbul")
    except Exception:  # pragma: no cover - Python builds normally ship tzdata on runners.
        local_zone = timezone(timedelta(hours=3))
    local = datetime.combine(day, dt_time(hour=6, minute=30), tzinfo=local_zone)
    return local.astimezone(timezone.utc)


def get_page(session: requests.Session, url: str) -> tuple[int, str]:
    parsed = urlparse(url)
    if parsed.scheme != "https" or parsed.netloc != "neredeucuz.com.tr":
        raise ValueError(f"Beklenmeyen kaynak adresi: {url}")
    response = session.get(
        url,
        headers={
            "User-Agent": USER_AGENT,
            "Accept": "text/html,application/xhtml+xml",
            "Accept-Language": "tr-TR,tr;q=0.9,en;q=0.5",
        },
        timeout=TIMEOUT,
        allow_redirects=True,
    )
    if len(response.content) > MAX_BYTES:
        raise ValueError("Sayfa 5 MB sınırını aşıyor.")
    content_type = response.headers.get("Content-Type", "").lower()
    if response.status_code == 200 and not any(
        kind in content_type for kind in ("html", "text", "xml")
    ):
        raise ValueError(f"HTML/XML sayfası bekleniyordu; Content-Type={content_type!r}")
    response.encoding = response.apparent_encoding or response.encoding
    time.sleep(REQUEST_DELAY_SECONDS)
    return response.status_code, response.text


def discover_category_pages(*documents: str) -> list[str]:
    """Find category URLs from HTML links and XML sitemap documents."""
    categories: set[str] = set()
    for document in documents:
        # XML sitemap documents are handled below, not with the HTML parser.
        if not document.lstrip().startswith("<?xml") and "<urlset" not in document[:500].lower() and "<sitemapindex" not in document[:500].lower():
            soup = BeautifulSoup(document, "html.parser")
            for anchor in soup.find_all("a", href=True):
                absolute = urljoin(BASE_URL, anchor["href"])
                parsed = urlparse(absolute)
                if parsed.netloc != "neredeucuz.com.tr":
                    continue
                match = re.fullmatch(r"/kategori/([^/]+)/?", unquote(parsed.path))
                if match and match.group(1) not in {"kategori", "tum"}:
                    categories.add(absolute.rstrip("/"))

        # Parse XML sitemaps with the standard library (no lxml dependency).
        try:
            root = ElementTree.fromstring(document)
        except ElementTree.ParseError:
            continue
        for loc in root.iter():
            if loc.tag.rsplit("}", 1)[-1].lower() != "loc" or not loc.text:
                continue
            absolute = urljoin(BASE_URL, loc.text.strip())
            parsed = urlparse(absolute)
            if parsed.netloc != "neredeucuz.com.tr":
                continue
            match = re.fullmatch(r"/kategori/([^/]+)/?", unquote(parsed.path))
            if match and match.group(1) not in {"kategori", "tum"}:
                categories.add(absolute.rstrip("/"))
    return sorted(categories)


def discover_sitemap_urls(*documents: str) -> list[str]:
    """Extract same-domain sitemap URLs advertised by robots.txt or sitemap indexes."""
    urls: set[str] = set()
    for document in documents:
        for match in re.findall(r"(?im)^\s*sitemap:\s*(https?://\S+)", document):
            absolute = urljoin(BASE_URL, match.strip())
            if urlparse(absolute).netloc == "neredeucuz.com.tr":
                urls.add(absolute)
        try:
            root = ElementTree.fromstring(document)
        except ElementTree.ParseError:
            continue
        for loc in root.iter():
            if loc.tag.rsplit("}", 1)[-1].lower() != "loc" or not loc.text:
                continue
            absolute = urljoin(BASE_URL, loc.text.strip())
            parsed = urlparse(absolute)
            if parsed.netloc == "neredeucuz.com.tr" and parsed.path.lower().endswith(".xml"):
                urls.add(absolute)
    return sorted(urls)


def discover_product_pages(*documents: str) -> list[tuple[str, str]]:
    """Collect every public /fiyat/{slug} link found across supplied catalogue pages."""
    products: dict[str, str] = {}
    for html in documents:
        soup = BeautifulSoup(html, "html.parser")
        for anchor in soup.find_all("a", href=True):
            absolute = urljoin(BASE_URL, anchor["href"])
            parsed = urlparse(absolute)
            if parsed.netloc != "neredeucuz.com.tr":
                continue
            match = re.fullmatch(r"/fiyat/([^/]+)/?", unquote(parsed.path))
            if not match:
                continue
            slug = match.group(1).strip()
            if slug and slug not in {"kategori", "tum"}:
                products[slug] = f"{BASE_URL}/fiyat/{slug}"
    if len(products) < 3:
        raise RuntimeError(
            f"Ürün kataloğundan yeterli ürün yolu okunamadı ({len(products)} bulundu). "
            "Mevcut prices.json korunacak."
        )
    if len(products) > MAX_PRODUCT_PAGES:
        raise RuntimeError(
            f"Ürün yolu sayısı güvenli sınırı aşıyor ({len(products)} > {MAX_PRODUCT_PAGES})."
        )
    return sorted(products.items())


def discover_market_pages(product_slug: str, html: str) -> list[tuple[str, str, str]]:
    soup = BeautifulSoup(html, "html.parser")
    found: dict[tuple[str, str], tuple[str, str, str]] = {}
    for anchor in soup.find_all("a", href=True):
        absolute = urljoin(BASE_URL, anchor["href"])
        parsed = urlparse(absolute)
        parts = [unquote(part) for part in parsed.path.strip("/").split("/")]
        if len(parts) != 3 or parts[0] != "market" or parts[2] != product_slug:
            continue
        market_slug = parts[1].lower()
        retailer = RETAILERS.get(market_slug)
        if retailer:
            found[(market_slug, product_slug)] = (market_slug, retailer, absolute)
    return list(found.values())


def visible_section_after_h1(soup: BeautifulSoup) -> tuple[str, str]:
    h1 = soup.find("h1")
    if h1 is None:
        raise ValueError("Market sayfasında ürün başlığı (H1) bulunamadı.")
    title = " ".join(h1.get_text(" ", strip=True).split())
    lines: list[str] = []
    for node in h1.find_all_next(string=True):
        text = " ".join(str(node).split())
        if not text:
            continue
        ancestor = node.parent
        stop_heading = False
        while ancestor is not None and ancestor is not h1:
            if getattr(ancestor, "name", None) in {"h2", "h3"}:
                stop_heading = True
                break
            ancestor = ancestor.parent
        if stop_heading and "hangi markette ne kadar" in normalize_text(text):
            break
        lines.append(text)
    return title, " ".join(lines)


def parse_market_page(
    html: str,
    *,
    product_slug: str,
    market_slug: str,
    retailer: str,
    source_url: str,
    now: datetime | None = None,
) -> dict[str, Any] | None:
    soup = BeautifulSoup(html, "html.parser")
    title, section = visible_section_after_h1(soup)
    normalized = normalize_text(section)
    if "henüz derlenemedi" in normalized or "henuz derlenemedi" in normalized:
        return None

    package = PACKAGE_LINE_RE.search(section)
    if not package:
        return None

    package_price = parse_turkish_price(package.group("price"))
    product_name = " ".join(package.group("name").split()).strip(" .·•")
    if len(product_name) < 4:
        return None
    # The source's generic /fiyat/tavuk page can currently contain an egg result.
    # Never publish a semantically unrelated product under the chicken key.
    normalized_product_name = normalize_text(product_name)
    if product_slug == "tavuk" and "yumurta" in normalized_product_name:
        return None
    quantity = quantity_from_name(product_name)
    if not quantity:
        return None

    date_match = DATE_RE.search(section)
    if not date_match:
        # No dated source observation means no fresh record is emitted.
        return None
    observed_at = site_date_to_utc(date_match.group(1))
    current_time = now or now_utc()
    age = current_time.astimezone(timezone.utc) - observed_at
    availability = "page_price_visible"
    if age < timedelta(0) or age > timedelta(days=FRESH_DAYS):
        availability = "stale_last_success"

    unit_match = UNIT_PRICE_RE.search(section)
    unit_price = parse_turkish_price(unit_match.group(1)) if unit_match else None
    unit_measure = unit_match.group(2).lower() if unit_match else None

    return {
        "productKey": canonical_product_key(product_slug),
        "retailer": retailer,
        "sourceId": f"neredeucuz_{market_slug.replace('-', '_')}",
        "name": product_name,
        "matchedName": product_slug.replace("-", " "),
        "quantity": quantity,
        "regularPrice": package_price,
        "displayedPrice": package_price,
        "loyaltyPrice": None,
        "unitPrice": unit_price,
        "unitMeasure": unit_measure,
        "currency": "TRY",
        "region": "Genel fiyat",
        "observedAt": observed_at.isoformat(timespec="seconds").replace("+00:00", "Z"),
        "sourceUrl": source_url,
        "availability": availability,
        "priceNote": (
            "Neredeucuz tarafından yayımlanan, konum gerektirmeyen genel zincir referans fiyatı. "
            "Birim fiyat bilgi amaçlıdır; şube, stok ve kampanya koşullarında farklılık olabilir."
        ),
        "sourceTitle": title,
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


def previous_key(item: dict[str, Any]) -> tuple[str, str]:
    return str(item.get("sourceId", "")), str(item.get("productKey", ""))


def run_crawler() -> dict[str, Any]:
    session = requests.Session()
    home_status, home_html = get_page(session, BASE_URL + "/")
    if home_status != 200:
        raise RuntimeError(f"Neredeucuz ana sayfası HTTP {home_status}; mevcut fiyat dosyası korunacak.")

    status, catalogue_html = get_page(session, CATALOG_URL)
    if status != 200:
        raise RuntimeError(f"Neredeucuz ürün kataloğu HTTP {status}; mevcut fiyat dosyası korunacak.")

    # Discover all public category URLs through page links and the site's
    # robots.txt / sitemap index. This avoids guessing category slugs.
    robots_status, robots_text = get_page(session, f"{BASE_URL}/robots.txt")
    sitemap_documents: list[str] = []
    sitemap_queue = set(discover_sitemap_urls(robots_text)) if robots_status == 200 else set()
    sitemap_queue.update({f"{BASE_URL}/sitemap.xml", f"{BASE_URL}/sitemap_index.xml"})
    visited_sitemaps: set[str] = set()
    while sitemap_queue and len(visited_sitemaps) < 20:
        sitemap_url = sitemap_queue.pop()
        if sitemap_url in visited_sitemaps:
            continue
        visited_sitemaps.add(sitemap_url)
        try:
            sitemap_status, sitemap_text = get_page(session, sitemap_url)
            if sitemap_status != 200:
                continue
            sitemap_documents.append(sitemap_text)
            sitemap_queue.update(
                set(discover_sitemap_urls(sitemap_text)) - visited_sitemaps
            )
        except Exception as exc:
            log.warning("Site haritası atlandı (%s): %s", sitemap_url, exc)

    category_urls = set(
        discover_category_pages(home_html, catalogue_html, *sitemap_documents)
    )
    category_documents: list[str] = []
    for category_url in category_urls:
        try:
            category_status, category_html = get_page(session, category_url)
            if category_status == 200:
                category_documents.append(category_html)
            else:
                log.warning("Kategori sayfası alınamadı (%s): HTTP %s", category_url, category_status)
        except Exception as exc:
            log.warning("Kategori sayfası atlandı (%s): %s", category_url, exc)

    products = discover_product_pages(home_html, catalogue_html, *category_documents)
    # Use only product pages discovered from real public links on the home,
    # catalogue, and category pages. Do not guess /fiyat/{slug} paths: many
    # plausible Turkish names are not valid source pages (HTTP 404).
    product_map = dict(products)
    products = sorted(product_map.items())
    log.info(
        "Ana sayfa, katalog ve %d kategori sayfasından %d ürün bağlantısı bulundu.",
        len(category_documents), len(products),
    )

    retailer_stats: dict[str, dict[str, Any]] = {
        market_slug: {"retailer": retailer, "pagesChecked": 0, "pagesOk": 0, "productsFound": 0, "errors": 0}
        for market_slug, retailer in RETAILERS.items()
    }
    latest: dict[tuple[str, str], dict[str, Any]] = {}
    market_pages_checked = 0
    product_pages_ok = 0

    for product_slug, product_url in products:
        try:
            product_status, product_html = get_page(session, product_url)
            if product_status != 200:
                log.warning("Ürün listesi alınamadı (%s): HTTP %s", product_slug, product_status)
                continue
            product_pages_ok += 1
            market_pages = discover_market_pages(product_slug, product_html)
        except Exception as exc:
            log.warning("Ürün sayfası atlandı (%s): %s", product_slug, exc)
            continue

        for market_slug, retailer, market_url in market_pages:
            market_pages_checked += 1
            if market_pages_checked > MAX_RETAILER_PAGES:
                raise RuntimeError("Market sayfası sayısı güvenli sınırı aşıyor.")
            stats = retailer_stats[market_slug]
            stats["pagesChecked"] += 1
            try:
                page_status, market_html = get_page(session, market_url)
                if page_status != 200:
                    stats["errors"] += 1
                    log.warning("%s / %s: HTTP %s", retailer, product_slug, page_status)
                    continue
                stats["pagesOk"] += 1
                record = parse_market_page(
                    market_html,
                    product_slug=product_slug,
                    market_slug=market_slug,
                    retailer=retailer,
                    source_url=market_url,
                )
                if record is None:
                    continue
                key = (record["sourceId"], record["productKey"])
                latest[key] = record
                stats["productsFound"] += 1
            except Exception as exc:
                stats["errors"] += 1
                log.warning("%s / %s doğrulanamadı: %s", retailer, product_slug, exc)

    if product_pages_ok < 10:
        raise RuntimeError(
            f"Neredeucuz ürün sayfalarının yalnızca {product_pages_ok} tanesi okunabildi; "
            "mevcut prices.json korunacak."
        )

    return {
        "products": products,
        "productPagesOk": product_pages_ok,
        "marketPagesChecked": market_pages_checked,
        "retailerStats": retailer_stats,
        "records": latest,
    }


def main() -> int:
    previous = load_previous()
    previous_items = {
        previous_key(item): item
        for item in previous.get("items", [])
        if isinstance(item, dict) and item.get("sourceId") and item.get("productKey")
    }

    result = run_crawler()
    collected = dict(result["records"])

    # Keep old, formerly valid Neredeucuz records only as visibly stale history.
    for key, old in previous_items.items():
        if key in collected:
            continue
        if not str(old.get("sourceId", "")).startswith("neredeucuz_"):
            continue
        stale = dict(old)
        stale["availability"] = "stale_last_success"
        note = str(stale.get("priceNote") or "")
        if "eski" not in normalize_text(note):
            stale["priceNote"] = (note + " Önceki başarılı kayıt; güncel fiyat olarak kullanılmıyor.").strip()
        collected[key] = stale

    sources: list[dict[str, Any]] = []
    for market_slug, stats in result["retailerStats"].items():
        # Store IDs are unique per retailer, and item.sourceId uses the same value.
        status = "ok" if stats["pagesOk"] > 0 else "failed"
        sources.append({
            "sourceId": f"neredeucuz_{market_slug.replace('-', '_')}",
            "retailer": stats["retailer"],
            "status": status,
            "checkedAt": now_iso(),
            "pagesChecked": stats["pagesChecked"],
            "pagesOk": stats["pagesOk"],
            "productsFound": stats["productsFound"],
            "errors": stats["errors"],
        })

    if not any(source["status"] == "ok" for source in sources):
        raise RuntimeError("Hiçbir market kaynağı okunamadı; mevcut prices.json korunuyor.")
    if len(collected) < 5:
        raise RuntimeError(
            f"Yalnızca {len(collected)} fiyat kaydı elde edildi; güvenli eşik 5. "
            "Mevcut prices.json korunuyor."
        )

    payload = {
        "schemaVersion": 2,
        "currency": "TRY",
        "updatedAt": now_iso(),
        "dataProvider": "Neredeucuz",
        "dataScope": "Konum gerektirmeyen genel zincir referans fiyatları; Neredeucuz herkese açık katalog ve kategori sayfalarında bulunan ürünler. Şube bazlı canlı fiyat değildir.",
        "catalogueProducts": len(result["products"]),
        "catalogueScope": "Herkese açık /fiyat ve /kategori sayfalarında bağlantısı bulunan ürünler; kaynakta listelenmeyen ürünler bu veri akışına dahil değildir.",
        "marketPagesChecked": result["marketPagesChecked"],
        "items": list(collected.values()),
        "sources": sources,
        "notConfigured": [
            {"retailer": "Getir", "reason": "Neredeucuz'un bu fiyat kataloğunda bulunmuyor."},
            {"retailer": "Yemeksepeti Market", "reason": "Neredeucuz'un bu fiyat kataloğunda bulunmuyor."},
            {"retailer": "Trendyol Go", "reason": "Neredeucuz'un bu fiyat kataloğunda bulunmuyor."},
        ],
        "disclaimer": (
            "Fiyatlar Neredeucuz'un konum bilgisi istemeden yayımladığı genel zincir referanslarıdır. "
            "Şube, stok, kampanya ve teslimat koşullarına göre kasadaki fiyat farklı olabilir. "
            "Yalnızca ürün adı, paket fiyatı, miktarı ve kaynak güncelleme tarihi birlikte doğrulanan kayıtlar "
            "güncel karşılaştırmaya alınır; eski kayıtlar stale_last_success olarak tutulur."
        ),
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    temp = OUT.with_suffix(".json.tmp")
    temp.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temp.replace(OUT)

    ok_markets = sum(1 for source in sources if source["status"] == "ok")
    current_records = sum(1 for item in collected.values() if item.get("availability") == "page_price_visible")
    log.info(
        "Tamamlandı: %d/%d market sayfası erişilebilir; %d ürün-market kaydı, %d güncel kayıt.",
        ok_markets, len(sources), len(collected), current_records,
    )
    for source in sources:
        log.info(
            "%s: %d/%d sayfa; %d fiyat kaydı; %d hata",
            source["retailer"], source["pagesOk"], source["pagesChecked"],
            source["productsFound"], source["errors"],
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
