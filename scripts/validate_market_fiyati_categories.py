#!/usr/bin/env python3
"""Validate whether category names actually filter Market Fiyati results.

Makes one page request per configured food category (six requests total),
prints a short product sample, and writes no files. Do not launch the full
catalogue crawler until category filtering is verified.
"""
from __future__ import annotations

import time
import requests

URL = "https://api.marketfiyati.org.tr/api/v3/searchByCategories"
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
CATEGORIES = [
    "Meyve ve Sebze",
    "Et, Tavuk ve Balık",
    "Süt Ürünleri ve Kahvaltılık",
    "Temel Gıda",
    "İçecek",
    "Atıştırmalık ve Tatlı",
]


def main() -> int:
    with requests.Session() as session:
        session.headers.update({
            "Accept": "application/json",
            "Content-Type": "application/json",
            "User-Agent": "Mozilla/5.0 Ispanak read-only category validation",
            "Origin": "https://marketfiyati.org.tr",
            "Referer": "https://marketfiyati.org.tr/",
        })
        for category in CATEGORIES:
            payload = {
                "menuCategory": True,
                "keywords": category,
                "pages": 0,
                "size": 25,
                "latitude": LATITUDE,
                "longitude": LONGITUDE,
                "distance": 10,
                "depots": DEPOTS,
            }
            try:
                response = session.post(URL, json=payload, timeout=30)
                print(f"\n[{category}] HTTP {response.status_code}")
                response.raise_for_status()
                data = response.json()
                rows = data.get("content", [])
                print("numberOfFound:", data.get("numberOfFound"))
                for item in rows[:8]:
                    print(" -", item.get("title"))
            except (requests.RequestException, ValueError) as exc:
                print("İstek başarısız:", repr(exc))
                print("Test durduruldu; kalan kategorilere istek gönderilmedi.")
                return 1
            time.sleep(3)
    print("\nKategori doğrulama tamamlandı. Hiçbir dosya değiştirilmedi.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
