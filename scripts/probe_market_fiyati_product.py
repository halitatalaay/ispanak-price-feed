#!/usr/bin/env python3
"""Read-only test for the public Market Fiyati product-identity endpoint.

Uses the exact product ID, coordinates, and 60 depot IDs copied from the
browser's observed request. It prints JSON and never writes prices.json.
"""
from __future__ import annotations

import json
import sys
from collections import Counter
from typing import Any

import requests

URL = "https://api.marketfiyati.org.tr/api/v2/searchByIdentity"
TIMEOUT = 25

PAYLOAD: dict[str, Any] = {
    "identity": "1T9S",
    "identityType": "id",
    "pages": 0,
    "size": 1,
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
        print("Gönderilen şube kodu:", len(PAYLOAD["depots"]))
        print("Market başına istenen şube:", dict(Counter(x.split("-", 1)[0] for x in PAYLOAD["depots"])))
        response = requests.post(
            URL,
            json=PAYLOAD,
            headers={
                "Accept": "application/json",
                "Content-Type": "application/json",
                "User-Agent": "IspanakPriceFeed/1.0 (read-only public data check)",
            },
            timeout=TIMEOUT,
        )
        print("HTTP:", response.status_code)
        print("Content-Type:", response.headers.get("Content-Type", ""))
        response.raise_for_status()
        try:
            data = response.json()
        except ValueError as exc:
            raise RuntimeError(
                f"Sunucu JSON yerine farklı yanıt verdi: {response.text[:500]}"
            ) from exc

        print("\n--- JSON RESPONSE ---")
        print(json.dumps(data, ensure_ascii=False, indent=2))

        products = data.get("content", []) if isinstance(data, dict) else []
        records = [
            item
            for product in products if isinstance(product, dict)
            for item in product.get("productDepotInfoList", [])
            if isinstance(item, dict)
        ]
        print("\nBulunan ürün:", len(products) if isinstance(products, list) else 0)
        print("Bulunan market/şube fiyatı:", len(records))
        print("Dönen market dağılımı:", dict(Counter(str(x.get("marketAdi", "")) for x in records)))
        print("Bu test prices.json dosyasını değiştirmedi.")
        return 0
    except (requests.RequestException, RuntimeError) as exc:
        print(f"Market Fiyatı ürün testi başarısız: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
