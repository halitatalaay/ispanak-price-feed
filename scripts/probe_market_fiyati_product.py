#!/usr/bin/env python3
"""Read-only test for the public Market Fiyati product-identity endpoint.

Uses only the product ID, coordinates, and depot IDs visible in the user's
browser Network payload. It prints the JSON response and never writes prices.json.
"""
from __future__ import annotations

import json
import sys
from typing import Any

import requests

URL = "https://api.marketfiyati.org.tr/api/v2/searchByIdentity"
TIMEOUT = 25

# Values copied from the observed browser request payload.
PAYLOAD: dict[str, Any] = {
    "identity": "1T9S",
    "identityType": "id",
    "pages": 0,
    "size": 1,
    "latitude": 40.9527367333736,
    "longitude": 28.87992697199207,
    "distance": 10,
    # The browser screenshot/message showed these IDs before truncating the list.
    # This is a limited diagnostic subset, not the full nearby-depot catalogue.
    "depots": [
        "migros-304",
        "sok-1180",
        "a101-E047",
        "migros-999",
        "migros-3103",
        "sok-9201",
        "sok-7181",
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

        content = data.get("content", []) if isinstance(data, dict) else []
        depot_records = []
        for product in content if isinstance(content, list) else []:
            if isinstance(product, dict):
                depot_records.extend(
                    item for item in product.get("productDepotInfoList", [])
                    if isinstance(item, dict)
                )
        print("\nBulunan ürün:", len(content) if isinstance(content, list) else 0)
        print("Bulunan market/şube fiyatı:", len(depot_records))
        print("Bu test prices.json dosyasını değiştirmedi.")
        return 0
    except (requests.RequestException, RuntimeError) as exc:
        print(f"Market Fiyatı ürün testi başarısız: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
