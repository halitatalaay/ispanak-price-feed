#!/usr/bin/env python3
"""Read-only check of Market Fiyati's public category catalogue endpoint."""
from __future__ import annotations

import json
import sys

import requests

URL = "https://api.marketfiyati.org.tr/api/v3/info/categories"


def main() -> int:
    try:
        response = requests.get(
            URL,
            headers={
                "Accept": "application/json",
                "User-Agent": "IspanakPriceFeed/1.0 (read-only public data check)",
            },
            timeout=25,
        )
        print("HTTP:", response.status_code)
        print("Content-Type:", response.headers.get("Content-Type", ""))
        response.raise_for_status()
        try:
            data = response.json()
        except ValueError as exc:
            raise RuntimeError(f"JSON olmayan yanıt: {response.text[:500]}") from exc

        print("\n--- CATEGORY RESPONSE ---")
        print(json.dumps(data, ensure_ascii=False, indent=2))
        print("\nÜst seviye veri türü:", type(data).__name__)
        if isinstance(data, list):
            print("Kategori kaydı:", len(data))
        elif isinstance(data, dict):
            print("Üst seviye alanlar:", list(data.keys()))
        print("Bu test hiçbir dosyayı değiştirmedi.")
        return 0
    except (requests.RequestException, RuntimeError) as exc:
        print(f"Kategori testi başarısız: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
