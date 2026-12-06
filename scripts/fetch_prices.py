                try:
                    price = float(str(raw_price).replace(",", "."))
                except (TypeError, ValueError):
                    continue
                if 0 < price < 1_000_000:
                    prices.append(round(price, 2))
            if prices:
                return name, list(dict.fromkeys(prices))
    return None, []


def nearest_product_text(soup: BeautifulSoup, source: dict[str, Any]) -> str:
    """Find a short ancestor around a matching product title and its price."""
    selectors = ["h1", "h2", "h3", "h4", "a", "span", "div"]
    for node in soup.find_all(selectors):
        node_text = " ".join(node.get_text(" ", strip=True).split())
        if not node_text or not has_required_terms(node_text, source):
            continue
        parent = node
        for _ in range(6):
            if parent is None:
                break
            text = " ".join(parent.get_text(" ", strip=True).split())
            if len(text) <= MAX_PRODUCT_CONTEXT_CHARS and has_required_terms(text, source):
                if parse_prices(text):
                    return text
            parent = parent.parent
    raise ValueError("Ürün adı, 1 kg bilgisi ve fiyat aynı ürün bölümünde doğrulanamadı; sayfa geneli fiyatı kullanılmadı.")


def interpret_prices(prices: list[float], product_text: str) -> tuple[float, float, float | None]:
    unique = list(dict.fromkeys(round(p, 2) for p in prices))
    if not unique:
        raise ValueError("Eşleşen ürün bölümünde fiyat bulunamadı.")
    if len(unique) > 2:
        raise ValueError(f"Aynı ürün alanında {len(unique)} farklı fiyat bulundu; otomatik seçim güvenli değil.")
    if len(unique) == 1:
        return unique[0], unique[0], None

    regular, displayed = max(unique), min(unique)
    ratio = regular / displayed if displayed else float("inf")
    if ratio > 2.5:
        raise ValueError(f"Normal/indirimli fiyat arasında olağandışı fark var ({regular:.2f}/{displayed:.2f}); inceleme gerekiyor.")
    if not PROMO_RE.search(product_text):
        raise ValueError("İki fiyat bulundu ancak indirim/üyelik etiketi doğrulanamadı; fiyat otomatik yayınlanmadı.")
    loyalty = displayed if re.search(r"money", product_text, re.I) else None
    return regular, displayed, loyalty


def make_record(source: dict[str, Any], soup: BeautifulSoup) -> dict[str, Any]:
    structured_name, structured_prices = extract_structured_product(soup, source)
    product_text = nearest_product_text(soup, source)
    prices = structured_prices or parse_prices(product_text)
    regular, displayed, loyalty = interpret_prices(prices, product_text)
    title = structured_name or source["target_terms"][0].title()
    return {
        "productKey": source["product_key"],
        "retailer": source["retailer"],
        "sourceId": source["source_id"],
        "name": title,
        "matchedName": " ".join(source["target_terms"]),
        "quantity": "1 kg",
        "regularPrice": round(regular, 2),
        "displayedPrice": round(displayed, 2),
        "loyaltyPrice": round(loyalty, 2) if loyalty is not None else None,
        "currency": "TRY",
        "region": source.get("region"),
        "observedAt": now_iso(),
        "sourceUrl": source["url"],
        "availability": "page_price_visible",
        "priceNote": "Fiyat eşleşen ürün bölümünden okundu; bölge, kampanya ve üyelik koşulları değişebilir.",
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


def main() -> int:
    previous = load_previous()
    previous_by_source = {item.get("sourceId"): item for item in previous.get("items", []) if isinstance(item, dict)}
    collected: dict[str, dict[str, Any]] = {}
    source_status: list[dict[str, Any]] = []

    for source in SOURCES:
        log.info("%s kaynağı okunuyor: %s", source["retailer"], source["url"])
        try:
            html = fetch_html(source["url"])
            soup = BeautifulSoup(html, "html.parser")
            record = make_record(source, soup)
            collected[source["source_id"]] = record
            source_status.append({"sourceId": source["source_id"], "retailer": source["retailer"], "status": "ok", "checkedAt": record["observedAt"]})
            log.info("  -> %.2f TL (ürün bölümünde doğrulandı)", record["displayedPrice"])
        except Exception as exc:
            log.warning("%s güncel fiyat olarak doğrulanamadı: %s", source["retailer"], exc)
            old = previous_by_source.get(source["source_id"])
            if old:
                old = dict(old)
                old["availability"] = "stale_last_success"
                collected[source["source_id"]] = old
            source_status.append({"sourceId": source["source_id"], "retailer": source["retailer"], "status": "failed", "message": str(exc), "checkedAt": now_iso()})
        time.sleep(1.25)

    if not collected:
        log.error("Hiçbir kaynakta kayıt yok; mevcut JSON korunuyor.")
        return 1

    payload = {
        "schemaVersion": 2,
        "currency": "TRY",
        "updatedAt": now_iso(),
        "items": list(collected.values()),
        "sources": source_status,
        "notConfigured": NOT_CONFIGURED,
        "disclaimer": "Yalnızca ürün adı, miktarı ve fiyatı aynı ürün bölümünde doğrulanan kayıtlar güncel sayılır. availability=stale_last_success olan kayıtlar eski fiyatlardır.",
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    temp = OUT.with_suffix(".json.tmp")
    temp.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temp.replace(OUT)
