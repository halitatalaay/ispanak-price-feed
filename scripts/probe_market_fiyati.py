#!/usr/bin/env python3
"""Read-only connectivity and Fatih depot probe for Market Fiyatı.

This script does not write prices.json. It discovers nearby depots around the
fixed Fatih reference point and checks their reverse-geocoded district before
we enable the production importer.
"""
from __future__ import annotations

import json
import sys
from typing import Any

import requests

API_BASE = "https://api.marketfiyati.org.tr"
MAP_BASE = "https://harita.marketfiyati.org.tr/Service/api/v1"
LATITUDE = 41.019580
LONGITUDE = 28.947260
DISTANCE_KM = 4
TIMEOUT = 25


def request_json(method: str, url: str, **kwargs: Any) -> Any:
    response = requests.request(
        method,
        url,
        headers={"Accept": "application/json", "Content-Type": "application/json"},
        timeout=TIMEOUT,
        allow_redirects=False,
        **kwargs,
    )
    print(f"{method} {url} -> HTTP {response.status_code}")
    response.raise_for_status()
    try:
        return response.json()
    except ValueError as exc:
        raise RuntimeError(f"JSON olmayan yanıt: {response.text[:300]}") from exc


def district_from_reverse_geocode(lat: float, lon: float) -> str | None:
    data = request_json(
        "GET",
        f"{MAP_BASE}/ReverseGeocode",
        params={"Lat": lat, "Lon": lon},
    )
    if isinstance(data, dict):
        # Keep the complete response visible if the upstream schema differs.
        return str(data.get("Ilce_Adi") or data.get("district") or data.get("display_name") or "")
    return json.dumps(data, ensure_ascii=False)[:300]


def main() -> int:
    try:
        depots = request_json(
            "POST",
            f"{API_BASE}/api/v2/nearest",
            json={
                "latitude": LATITUDE,
                "longitude": LONGITUDE,
                "distance": DISTANCE_KM,
            },
        )
        if not isinstance(depots, list):
            raise RuntimeError("Yakındaki şubeler yanıtı beklenen liste biçiminde değil.")
        print(f"\nFatih referans noktasına {DISTANCE_KM} km içinde dönen şube: {len(depots)}")
        for depot in depots:
            if not isinstance(depot, dict):
                continue
            location = depot.get("location") or {}
            lat = location.get("lat")
            lon = location.get("lon")
            print("\n--- ŞUBE ---")
            print("Zincir:", depot.get("marketName"))
            print("Şube:", depot.get("sellerName"))
            print("Şube ID:", depot.get("id"))
            print("API mesafesi (metre):", depot.get("distance"))
            if isinstance(lat, (int, float)) and isinstance(lon, (int, float)):
                try:
                    print("Ters adres/ilçe:", district_from_reverse_geocode(lat, lon))
                except Exception as exc:
                    print("Ters adres doğrulanamadı:", exc)
            else:
                print("Koordinat bilgisi eksik; ilçe doğrulanamadı.")

        print("\n--- KATEGORİ SERVİSİ ---")
        categories = request_json("GET", f"{API_BASE}/api/v3/info/categories")
        if isinstance(categories, dict):
            print(json.dumps(categories, ensure_ascii=False)[:5000])
        else:
            print(json.dumps(categories, ensure_ascii=False)[:5000])
        print("\nKontrol tamamlandı. Bu betik fiyat dosyasını değiştirmedi.")
        return 0
    except Exception as exc:
        print(f"Market Fiyatı erişim kontrolü başarısız: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
