#!/usr/bin/env python3
"""Discover Market Fiyati food products by category (read-only, isolated output).

This is a catalogue discovery job, not the production price importer. It never
writes data/prices.json. It uses the fixed Bakirkoy reference coordinates and
the 60 depot IDs observed in the browser request supplied in this project.
"""
from __future__ import annotations

import json
import logging
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import requests

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data" / "marketfiyati_catalogue_probe.json"
BASE = "https://api.marketfiyati.org.tr"
CATEGORIES_URL = f"{BASE}/api/v3/info/categories"
SEARCH_URL = f"{BASE}/api/v3/searchByCategories"
LATITUDE = 40.9527367333736
LONGITUDE = 28.87992697199207
DISTANCE_KM = 10
PAGE_SIZE = 25  # API currently returns at most 25 records, regardless of requested size
MAX_PAGES_PER_CATEGORY = 800  # 18,662 results require about 747 pages at 25/page
REQUEST_DELAY = 1.2
MAX_RETRIES = 6
TIMEOUT = 45
USER_AGENT = "IspanakPriceFeed/1.0 (read-only category catalogue probe)"

# Food categories only; exact display names from the site's category tree.
FOOD_CATEGORIES = [
    "Meyve ve Sebze",
    "Et, Tavuk ve Balık",
    "Süt Ürünleri ve Kahvaltılık",
    "Temel Gıda",
    "İçecek",
    "Atıştırmalık ve Tatlı",
]

DEPOTS = [
    "migros-304", "sok-1180", "a101-E047", "migros-999", "migros-3103",
    "sok-9201", "sok-7181", "bim-Q023", "sok-5361", "migros-3333",
    "sok-1118", "carrefour-5275", "a101-8020", "bim-O533",
    "carrefour-5171", "sok-7161", "a101-4705", "migros-4313",
    "sok-9100", "migros-6404", "migros-237", "sok-662", "bim-H814",
    "sok-5115", "migros-3411", "bim-H822", "migros-3501", "sok-1827",
    "bim-R646", "bim-T770", "a101-8324", "migros-2773",
    "carrefour-2044", "bim-5560", "bim-J829", "a101-9247",
    "bim-5561", "tarim_kredi-7390", "a101-H233", "bim-H819",
    "a101-4730", "tarim_kredi-7330", "a101-0089", "tarim_kredi-6709",
    "a101-G635", "a101-H380", "tarim_kredi-5455", "carrefour-5399",
    "carrefour-1014", "tarim_kredi-7496", "carrefour-5020",
    "carrefour-5230", "carrefour-3180", "carrefour-5459",
    "tarim_kredi-7424", "carrefour-5003", "tarim_kredi-5068",
    "tarim_kredi-5457", "tarim_kredi-7232", "tarim_kredi-7285",
]

logging.basicConfig(level=logging.INFO, format="%(levelname)s: %(message)s")
log = logging.getLogger("ispanak-marketfiyati-catalogue")


def request_json(session: requests.Session, method: str, url: str, **kwargs: Any) -> Any:
    last_error: Exception | None = None
    for attempt in range(1, MAX_RETRIES + 1):
        try:
            response = session.request(method, url, timeout=TIMEOUT, **kwargs)
            log.info("%s %s -> HTTP %s", method, url, response.status_code)
            if response.status_code == 429 or response.status_code >= 500:
                response.raise_for_status()
            response.raise_for_status()
            try:
                data = response.json()
            except ValueError as exc:
                raise RuntimeError(f"JSON bekleniyordu; yanıt: {response.text[:500]}") from exc
            time.sleep(REQUEST_DELAY)
            return data
        except requests.RequestException as exc:
            last_error = exc
            if attempt >= MAX_RETRIES:
                break
            wait = min(60, 2 ** attempt)
            log.warning(
                "Bağlantı/servis hatası (%d/%d): %s. %d saniye sonra tekrar denenecek.",
                attempt, MAX_RETRIES, exc, wait,
            )
            time.sleep(wait)
    raise RuntimeError(f"{MAX_RETRIES} denemeden sonra istek başarısız: {last_error}")


def flatten_category_names(data: Any) -> set[str]:
    if not isinstance(data, dict) or not isinstance(data.get("content"), list):
        raise RuntimeError("Kategori yanıtı beklenen {content:[...]} biçiminde değil.")
    names: set[str] = set()

    def visit(nodes: list[Any]) -> None:
        for node in nodes:
            if not isinstance(node, dict):
                continue
            name = node.get("name")
            if isinstance(name, str):
                names.add(name.strip())
            children = node.get("children")
            if isinstance(children, list):
                visit(children)

    visit(data["content"])
    return names


def validate_product(product: Any) -> bool:
    return (
        isinstance(product, dict)
        and isinstance(product.get("id"), str)
        and bool(product.get("id"))
        and isinstance(product.get("title"), str)
        and bool(product.get("title"))
        and isinstance(product.get("productDepotInfoList"), list)
    )


def main() -> int:
    session = requests.Session()
    session.headers.update({
        "Accept": "application/json",
        "Content-Type": "application/json",
        "User-Agent": USER_AGENT,
    })

    try:
        category_data = request_json(session, "GET", CATEGORIES_URL)
        available_names = flatten_category_names(category_data)
        selected = [name for name in FOOD_CATEGORIES if name in available_names]
        missing = [name for name in FOOD_CATEGORIES if name not in available_names]
        if not selected:
            raise RuntimeError("Beklenen gıda kategorileri kategori ağacında bulunamadı.")

        log.info("Bulunan gıda kategorileri: %s", ", ".join(selected))
        if missing:
            log.warning("Kategori ağacında bulunamayanlar: %s", ", ".join(missing))

        products_by_id: dict[str, dict[str, Any]] = {}
        category_stats: list[dict[str, Any]] = []

        for category in selected:
            page = 0
            found_total: int | None = None
            category_count = 0
            while page < MAX_PAGES_PER_CATEGORY:
                payload = {
                    "menuCategory": True,
                    "keywords": category,
                    "pages": page,
                    "size": PAGE_SIZE,
                    "latitude": LATITUDE,
                    "longitude": LONGITUDE,
                    "distance": DISTANCE_KM,
                    "depots": DEPOTS,
                }
                result = request_json(session, "POST", SEARCH_URL, json=payload)
                if not isinstance(result, dict) or not isinstance(result.get("content"), list):
                    raise RuntimeError(f"{category!r} sayfa {page}: beklenmeyen arama yanıtı.")
                content = result["content"]
                if found_total is None:
                    raw_total = result.get("numberOfFound")
                    found_total = raw_total if isinstance(raw_total, int) and raw_total >= 0 else None
                    log.info("%s: numberOfFound=%s", category, found_total)
                if not content:
                    break
                for product in content:
                    if not validate_product(product):
                        raise RuntimeError(
                            f"{category!r} sayfa {page}: ürün kaydı zorunlu alanları taşımıyor."
                        )
                    product_id = product["id"]
                    # Preserve every returned field; categories are recorded separately.
                    existing = products_by_id.get(product_id)
                    if existing is None:
                        products_by_id[product_id] = dict(product)
                        products_by_id[product_id]["discoveredInCategories"] = [category]
                    elif category not in existing["discoveredInCategories"]:
                        existing["discoveredInCategories"].append(category)
                    category_count += 1
                log.info("%s: sayfa %d, %d ürün", category, page, len(content))
                page += 1
                if found_total is not None and page * PAGE_SIZE >= found_total:
                    break
                if len(content) < PAGE_SIZE:
                    break
            else:
                log.warning(
                    "%s: %d sayfalık güvenlik sınırına ulaşıldı; kategori kısmi olarak kaydedilecek.",
                    category, MAX_PAGES_PER_CATEGORY,
                )
            category_stats.append({
                "category": category,
                "reportedNumberOfFound": found_total,
                "recordsReceived": category_count,
            })

        if not products_by_id:
            raise RuntimeError("Kategori aramalarından ürün dönmedi; çıktı dosyası oluşturulmadı.")

        output = {
            "schemaVersion": 1,
            "dataProvider": "Market Fiyati",
            "purpose": "catalogue_discovery_probe_only",
            "isComplete": all(
                (stat.get("reportedNumberOfFound") is not None
                 and stat["recordsReceived"] >= stat["reportedNumberOfFound"])
                for stat in category_stats
            ),
            "region": "Bakırköy referans koordinatı; şube adresleri ayrıca doğrulanmadı",
            "coordinates": {"latitude": LATITUDE, "longitude": LONGITUDE},
            "distanceKm": DISTANCE_KM,
            "depotCount": len(DEPOTS),
            "fetchedAt": datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z"),
            "categoryStats": category_stats,
            "productCount": len(products_by_id),
            "products": list(products_by_id.values()),
            "warning": (
                "Tanılama kataloğudur. API bu sorguda sayfa boyutunu 25 kayıtla "
                "sınırlıyor; kategori sonuçları eksik kalmış olabilir. Fiyatların tüm "
                "İstanbul/Bakırköy marketlerini kapsadığı veya şubelerin aynı ilçede "
                "olduğu garanti edilmez. Bu dosya production prices.json değildir."
            ),
        }
        OUT.parent.mkdir(parents=True, exist_ok=True)
        temp = OUT.with_suffix(".json.tmp")
        temp.write_text(json.dumps(output, ensure_ascii=False, indent=2), encoding="utf-8")
        temp.replace(OUT)

        print("\n--- TEST ÖZETİ ---")
        print("Kategoriler:", len(category_stats))
        print("Benzersiz ürün:", len(products_by_id))
        print("Şube kodu:", len(DEPOTS))
        print("Tanılama çıktısı:", OUT.relative_to(ROOT))
        print("data/prices.json değiştirilmedi.")
        return 0
    except (requests.RequestException, RuntimeError, OSError) as exc:
        log.error("Katalog keşfi başarısız: %s", exc)
        print("Mevcut data/prices.json dosyasına dokunulmadı.", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
