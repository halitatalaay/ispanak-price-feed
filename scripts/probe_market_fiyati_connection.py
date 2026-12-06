#!/usr/bin/env python3
"""One-request connectivity check for the Market Fiyati category API.

Makes exactly one category-search request. It does not paginate, retry, or
write any files. Use this before restarting the full catalogue crawler.
"""
from __future__ import annotations

import requests

URL = "https://api.marketfiyati.org.tr/api/v3/searchByCategories"
PAYLOAD = {
    "menuCategory": True,
    "keywords": "Meyve ve Sebze",
    "pages": 0,
    "size": 25,
    "latitude": 40.9527367333736,
    "longitude": 28.87992697199207,
    "distance": 10,
    "depots": [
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
    ],
}


def main() -> int:
    try:
        response = requests.post(
            URL,
            json=PAYLOAD,
            headers={
                "Accept": "application/json",
                "Content-Type": "application/json",
                "User-Agent": "Mozilla/5.0 Ispanak read-only connectivity check",
                "Origin": "https://marketfiyati.org.tr",
                "Referer": "https://marketfiyati.org.tr/",
            },
            timeout=30,
        )
        print("HTTP:", response.status_code)
        response.raise_for_status()
        data = response.json()
        rows = data.get("content", []) if isinstance(data, dict) else []
        print("numberOfFound:", data.get("numberOfFound") if isinstance(data, dict) else "yok")
        print("Dönen ürün:", len(rows))
        for item in rows[:3]:
            print("-", item.get("title"), "| ID:", item.get("id"))
        print("Bağlantı testi başarılı. Hiçbir dosya değiştirilmedi.")
        return 0
    except requests.RequestException as exc:
        print("Bağlantı testi başarısız:", repr(exc))
        print("Tam katalog otomasyonunu yeniden başlatmayın; API erişimi geri gelmemiş.")
        return 1
    except ValueError as exc:
        print("Sunucu geçerli JSON döndürmedi:", exc)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
