#!/usr/bin/env python3
"""Read-only test of Market Fiyati category-search page-size limits.

Requests only page 0 of one category at several sizes. It does not save data
or modify prices.json. This determines an efficient page size before the
full catalogue job is allowed to run.
"""
from __future__ import annotations

import time
from typing import Any

import requests

BASE = "https://api.marketfiyati.org.tr"
URL = f"{BASE}/api/v3/searchByCategories"
LATITUDE = 40.9527367333736
LONGITUDE = 28.87992697199207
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
SIZES = (100, 250, 500)


def main() -> int:
    session = requests.Session()
    session.headers.update({
        "Accept": "application/json",
        "Content-Type": "application/json",
        "User-Agent": "IspanakPriceFeed/1.0 (read-only page-size probe)",
    })
    for size in SIZES:
        payload: dict[str, Any] = {
            "menuCategory": True,
            "keywords": "Meyve ve Sebze",
            "pages": 0,
            "size": size,
            "latitude": LATITUDE,
            "longitude": LONGITUDE,
            "distance": 10,
            "depots": DEPOTS,
        }
        try:
            response = session.post(URL, json=payload, timeout=30)
            print(f"size={size} -> HTTP {response.status_code}")
            response.raise_for_status()
            data = response.json()
            rows = data.get("content") if isinstance(data, dict) else None
            if not isinstance(rows, list):
                print("Beklenmeyen yanıt yapısı; test durduruldu.")
                return 1
            print(
                f"  dönen kayıt={len(rows)}, "
                f"numberOfFound={data.get('numberOfFound')}, "
                f"ilk ürün={rows[0].get('title') if rows else 'yok'}"
            )
        except (requests.RequestException, ValueError) as exc:
            print(f"  Bu sayfa boyutu kabul edilmedi: {exc}")
        time.sleep(0.5)
    print("Test tamamlandı. Fiyat dosyalarına hiçbir şey yazılmadı.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
