from __future__ import annotations

import re
import requests
from bs4 import BeautifulSoup

URLS = [
    "https://marketfiyati.org.tr/ara?q=süt",
    "https://marketfiyati.org.tr/detay/1T9S/icim-sut-1-lt",
]

HEADERS = {
    "User-Agent": "Mozilla/5.0 (compatible; IspanakPriceResearch/1.0)",
    "Accept": "text/html,application/xhtml+xml",
    "Accept-Language": "tr-TR,tr;q=0.9,en;q=0.8",
}

def main() -> None:
    session = requests.Session()
    session.headers.update(HEADERS)

    for url in URLS:
        print("\n" + "=" * 80)
        print("URL:", url)
        try:
            response = session.get(url, timeout=25)
            print("HTTP:", response.status_code)
            print("Content-Type:", response.headers.get("Content-Type", ""))
            print("Final URL:", response.url)
            response.raise_for_status()

            soup = BeautifulSoup(response.text, "html.parser")
            print("TITLE:", soup.title.get_text(" ", strip=True) if soup.title else "(title yok)")

            for tag in soup(["script", "style", "noscript"]):
                tag.decompose()
            visible_text = re.sub(r"\s+", " ", soup.get_text(" ", strip=True))
            print("VISIBLE TEXT (ilk 2500 karakter):")
            print(visible_text[:2500] or "(HTML içinde okunabilir metin yok)")

            print("HTML uzunluğu:", len(response.text))
            for needle in ("İçim Süt", "70,50", "Migros", "__NEXT_DATA__", "application/json"):
                print(f"{needle!r} bulundu mu:", needle.lower() in response.text.lower())

        except requests.RequestException as exc:
            print("ERİŞİM HATASI:", exc)

if __name__ == "__main__":
    main()
