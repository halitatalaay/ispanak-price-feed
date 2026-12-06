# ıspanak — market fiyat beslemesi

Bu depo, ıspanak Flutter uygulamasına doğrulanmış kaynak fiyat kayıtları sağlayan ayrı bir veri deposudur. Fiyatlar tahmin edilmez; kaynağın herkese açık sayfalarında ürün adı, paket miktarı, fiyat ve kaynak güncelleme tarihi birlikte okunabilen kayıtlar yayımlanır.

## Kaynak ve mevcut kapsam

Veri sağlayıcısı Neredeucuz'dur. Neredeucuz, kendi metodoloji sayfasında fiyatları Sanayi ve Teknoloji Bakanlığı ile TÜBİTAK'ın Market Fiyatı platformunun kamuya açık servisinden derlediğini, ürün ve il referans görüntülerini her gün 06:30'da (Türkiye saati) yenilediğini bildiriyor: https://neredeucuz.com.tr/metodoloji. Resmî Market Fiyatı sitesi ise 7 zincirde 50.000'den fazla üründen söz ediyor ve adres/harita noktası, 1–20 km mesafe ve seçilen yakın şubeler üzerinden şube bazlı karşılaştırma sunduğunu açıklıyor: https://marketfiyati.org.tr/.

Bu depodaki okuyucu Neredeucuz'un herkese açık `/fiyat` ürün bağlantılarını ve ürün-market sayfalarını okur. **Bu, sağlayıcının tüm ürün kataloğu değildir.** Kodda güvenlik sınırları olarak en fazla 100 ürün sayfası ve 700 market sayfası taranır. Depoya son kaydedilmiş veri görüntüsünde `catalogueProducts` alanı 58'dir; sonraki başarılı çalıştırmalarda sayı değişebilir.

Desteklenen zincirler: BİM, A101, ŞOK, Migros, CarrefourSA, Hakmar ve Tarım Kredi. Bir zincirin listede yer alması her ürün için fiyat bulunduğu anlamına gelmez.

## Konum doğruluğu — önemli

Şu anki `data/prices.json` **Türkiye geneli günlük zincir referans fiyatlarını** içerir. İl, ilçe veya tekil şube fiyatı değildir. Kullanıcı uygulamada il/ilçe seçse bile bu akış kendi başına o ilçedeki şube fiyatına dönüşmez. Uygulama bu verileri ilçe bazlı canlı fiyat gibi göstermemelidir.

İlçe bazlı karşılaştırma için önce kullanıcının seçtiği il ve ilçenin temsilî harita noktası belirlenmeli; ardından bu nokta ve seçilen mesafe ile yakın şubeler keşfedilmeli, kullanıcı/uygulama karşılaştırmaya dahil edilecek şubeleri seçmeli ve ürün fiyatları yalnızca bu şubelerden sorgulanmalıdır. İlçe merkezi koordinatı bir referans noktasıdır; ilçedeki her şubeyi kapsadığı garanti değildir. Resmî sitenin arayüzü bu tür adres/harita noktası ve mesafe seçimini destekler. Ancak bu depodaki Python okuyucu bu akışı henüz uygulamaz. Resmî olmayan API tarifleri doğrulanmış resmî dokümantasyon veya kullanım izni sayılmaz; API istemcisi eklemeden önce istek/yanıt biçimleri ve kullanım koşulları bağımsız olarak doğrulanmalıdır.

## Fiyat alanları ve güvenli gösterim

- `productKey`: alışveriş sepetindeki temel malzemeyle eşleştirme anahtarı.
- `name`, `quantity`: kaynakta görünen ürün adı ve paket miktarı.
- `regularPrice`, `displayedPrice`: kaynak sayfasında görülen paket fiyatı.
- `loyaltyPrice`: varsa üyelik koşullu fiyat; koşullar ayrıca belirtilmeden normal fiyat yerine kullanılmamalıdır.
- `observedAt`: kaynakta belirtilen fiyat güncelleme tarihi.
- `region`: kaydın bölgesel kapsam açıklaması.
- `availability`: `page_price_visible` güncel olarak okunan sayfa kaydı; `stale_last_success` geçmişte başarılı olmuş ama yeniden doğrulanmamış kayıt.

Yeniden okunamayan eski kayıtlar geçmiş bilgi olarak korunabilir; güncel fiyat karşılaştırmasına alınmamalıdır. Şube, stok, kampanya ve teslimat farkları kasadaki fiyatı değiştirebilir.

## Otomatik güncelleme

GitHub Actions iş akışı her gün `04:15 UTC` — Türkiye saatiyle `07:15` — çalışacak şekilde ayarlanmıştır. Kaynak günlük görüntüsünün 06:30'da yenilendiği bildirildiğinden bu saat sonrasına konmuştur. GitHub zamanlanmış işler gecikebilir; ekrandaki güncellik için dosyanın `updatedAt` ve her kaydın `observedAt` alanları esas alınmalıdır.

İş akışı önce `tests/` altındaki tüm `test_*.py` dosyalarını çalıştırır. Testler başarısızsa fiyat çekme adımına geçmez. Kaynaklardan yeterli kayıt elde edilemezse mevcut `prices.json` korunur.

## Windows / VS Code üzerinde çalıştırma

PowerShell terminalinde:

```powershell
py -m venv .venv
.\.venv\Scripts\Activate.ps1
py -m pip install -r requirements.txt
py -m unittest discover -s tests -p "test_*.py" -v
py scripts/fetch_prices.py
```

## Flutter uygulamasına bağlama

1. Uygulama projesinde `flutter pub add http` çalıştır.
2. `flutter/price_feed_service.dart` dosyasını uygulamanın `lib/` dizinine kopyala.
3. Raw JSON adresini `ISPANAK_PRICE_FEED_URL` tanımıyla ver:

```powershell
flutter run -d chrome --dart-define=ISPANAK_PRICE_FEED_URL=https://raw.githubusercontent.com/halitatalaay/ispanak-price-feed/main/data/prices.json
```

Servis yalnızca HTTPS adresini kabul eder. Kaynağın `availability` ve `sources.status` alanlarını kontrol et; `stale_last_success` kayıtlarını güncel fiyat gibi gösterme.

## Adil sepet karşılaştırması

Flutter uygulamasındaki karşılaştırma, seçili yedi zincirin tamamında fiyatı bulunan ortak malzemeler üzerinden yapılır. Her market için aynı sepet ihtiyacı miktarına göre maliyet hesaplanır; eksik fiyatlı ürünler sıralamaya alınmaz ve ayrı gösterilir. Paket maliyeti orantılı hesaplandığında bu değer kasada tam paket satın alırken ödenecek tutarla aynı olmayabilir.

## Sınırlar

- Bu okuyucu Neredeucuz'un herkese açık HTML sayfalarını okur; resmî Market Fiyatı API'si için yazılmış bir istemci değildir.
- Ürün ve market sayfası yapısı değişirse ayrıştırıcı testleri başarısız olabilir.
- Okunamayan veya güncelleme tarihi bulunmayan fiyatı güncel fiyat olarak yayımlamaz.
- Tüm ürün kataloğu, tüm şubeler veya ilçe bazlı canlı fiyat garantisi vermez.
