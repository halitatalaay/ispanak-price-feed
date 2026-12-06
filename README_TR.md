# ıspanak — herkese açık market ürün sayfası okuyucusu

Bu sürüm, giriş gerektirmeyen, normal tarayıcıda görülebilen ürün sayfalarını düşük sıklıkta okuyup `data/prices.json` dosyasına kaydetmek için hazırlanmıştır. CAPTCHA çözmez, oturum açmaz, uygulama içi özel API keşfetmez, proxy/IP döndürmez veya erişim engelini aşmaz.

## İlk aşamada tanımlı kaynaklar

- BİM: Nohut 1 kg aktüel ürün sayfası
- ŞOK: Anadolu Mutfağı Nohut 1 kg ürün sayfası
- CarrefourSA: Carrefour Nohut 1 kg ürün sayfası
- Migroskop: Reis Koçbaşı Nohut 1 kg kampanya sayfası
- Yemeksepeti / KOOP Market: mağaza kategori sayfası

Bunlar ilk test ürünüdür; henüz tüm kataloğu veya her tarif malzemesini kapsamaz. A101, Getir ve Trendyol Hızlı Market bu sürümde canlı kaynak olarak tanımlı değildir: herkese açık ve kararlı bir ürün/fiyat sayfası bu ilk geçişte doğrulanamadı. Bu mağazalara tahminî fiyat eklenmez.

## Yerelde çalıştırma (Windows)

PowerShell veya VS Code terminalinde:

```powershell
py -m venv .venv
.\.venv\Scripts\Activate.ps1
py -m pip install -r requirements.txt
py scripts/fetch_prices.py
```

Başlangıç `data/prices.json` dosyasında 6 Aralık 2026 tarihinde web üzerinden gözlemlenmiş BİM, CarrefourSA ve Migroskop nohut fiyatları bulunur. Bu değerler ilk bot çalıştırmasından önceki gözlem fotoğrafıdır; otomatik yenilenmiş fiyat değildir. Bot ilk başarılı çalıştırmada sayfaları yeniden okur ve yeni `observedAt` yazar. Başarılı kaynakların kayıtları `data/prices.json` dosyasına yazılır. Bir kaynak okunamazsa diğer kaynaklar denenmeye devam eder. Önceden başarılı fiyat varsa `stale_last_success` olarak korunur; bu kayıt canlı fiyat olarak gösterilmemelidir. Hiçbir kaynak başarılı olmazsa mevcut dosyanın üzerine yazılmaz.

## GitHub Actions kurulumu

1. GitHub'da **public** bir depo oluştur.
2. Bu klasörün içindeki dosyaları deponun köküne yükle: `.github/`, `scripts/`, `data/`, `flutter/`, `requirements.txt`.
3. GitHub → Actions sekmesine gir; workflow'u etkinleştir.
4. `Ispanak public market price reader` workflow'unu açıp **Run workflow** ile elle dene.
5. Loglarda her kaynak için `ok` veya `failed` durumunu kontrol et.

Otomatik çalışma saatleri UTC 04:17, 10:17, 16:17; Türkiye saatiyle 07:17, 13:17, 19:17'dir. GitHub zamanlanmış görevleri yoğunlukta gecikebilir; `observedAt` esas alınmalıdır.

## Flutter uygulamasına bağlama

1. Uygulama projesinde `flutter pub add http` çalıştır.
2. `flutter/price_feed_service.dart` dosyasını projendeki `lib/` altına kopyala.
3. GitHub deposundaki `data/prices.json` dosyasının raw URL'sini bul. Örnek biçim: `https://raw.githubusercontent.com/KULLANICI/DEPO/main/data/prices.json`.
4. Uygulamayı başlatırken:

```powershell
flutter run -d chrome --dart-define=ISPANAK_PRICE_FEED_URL=https://raw.githubusercontent.com/KULLANICI/DEPO/main/data/prices.json
```

5. Market karşılaştırma ekranında `GroceryPriceService().load()` kullan. `availability != page_price_visible` olan fiyatı güncel etiketiyle gösterme.

## Ürün eşleştirme

Şu an yalnızca 1 kg nohut örnek ürünü tanımlıdır. Bütün alışveriş sepetine genişletirken sadece ürün adı eşleşmesi kullanma. Öncelik:

1. Barkod (GTIN/EAN)
2. Ürün/marka + net gramaj/ml
3. Eşdeğer temel malzeme ve normalize birim fiyat (TL/kg veya TL/L)

Aynı malzeme olmak, aynı marka/paket olmak anlamına gelmez. Kullanıcıya marka ve gramaj farkını göster.

## Fiyat alanları

- `regularPrice`: ürün sayfasında görülen normal fiyat
- `displayedPrice`: sayfada öne çıkan fiyat
- `loyaltyPrice`: Money gibi üyelik şartlı özel fiyat varsa
- `observedAt`: botun sayfayı başarıyla okuyup kaydettiği an
- `region`: ürün sayfasının fiyatı bağladığı teslimat/mağaza bölgesi hakkında bilgi
- `availability`: `page_price_visible` veya `stale_last_success`

`observedAt` fiyatın tüm şubelerde geçerli olduğunu kanıtlamaz. Kampanya, stok, lokasyon, online/mağaza ve üyelik farklarını kullanıcıya göster.

## Bilinen sınırlamalar

- Herkese açık HTML'nin yapısı değişebilir; parser kaynak bazında başarısız olabilir.
- Site erişimi kesilirse veya bot/oturum gerektirirse kaynak başarısız olarak işaretlenir. Bu durumda önceki fiyat yeni fiyat gibi sunulmaz.
- ŞOK ve BİM bazı sayfalarda bölgesel veya kampanyalı fiyat sunabilir.
- Migroskop kampanya kataloğu, standart Migros Sanal Market fiyatı ile aynı kabul edilmemelidir.
- Yemeksepeti fiyatı belirli bir mağaza/bölgeye bağlı olabilir.
- Bu prototip ilk etapta bir test ürünü toplar; tüm tarif sepetine genişletme ayrı katalog eşleştirmesi gerektirir.
