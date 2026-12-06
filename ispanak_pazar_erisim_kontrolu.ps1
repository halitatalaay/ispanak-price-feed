# Ispanak - public market endpoint connectivity check
# No login, cookies, CAPTCHA, browser profile, or private credentials are used.

$checks = @(
    @{
        Name = 'Migros Sanal Market ürün arama'
        Url  = 'https://www.migros.com.tr/rest/search/screens/products?q=nohut&page=1&size=30'
        Expect = 'JSON'
    },
    @{
        Name = 'Yemeksepeti BİM mağaza sayfası'
        Url  = 'https://www.yemeksepeti.com/shop/i8wo/bim-i8wo'
        Expect = 'HTML'
    }
)

Write-Host ''
Write-Host 'ISPANAK - MARKET ERISIM KONTROLU' -ForegroundColor Cyan
Write-Host 'Bu test yalnızca herkese açık sayfalara giriş yapmadan istek gönderir.'
Write-Host 'Kişisel adres, hesap, çerez veya şifre gönderilmez.'
Write-Host ''

foreach ($check in $checks) {
    Write-Host ('Kontrol: ' + $check.Name) -ForegroundColor Yellow
    try {
        $response = Invoke-WebRequest -Uri $check.Url -Method Get -TimeoutSec 25 -MaximumRedirection 5 -UseBasicParsing -ErrorAction Stop
        $contentType = [string]$response.Headers['Content-Type']
        $bytes = 0
        if ($null -ne $response.RawContentLength) { $bytes = [int]$response.RawContentLength }

        Write-Host ('HTTP: ' + [int]$response.StatusCode) -ForegroundColor Green
        Write-Host ('Content-Type: ' + $contentType)
        Write-Host ('İçerik boyutu: ' + $bytes + ' bayt')

        if ($check.Expect -eq 'JSON') {
            try {
                $json = $response.Content | ConvertFrom-Json -ErrorAction Stop
                $products = $json.data.searchInfo.storeProductInfos
                if ($null -ne $products) {
                    Write-Host ('Migros ürün listesi: ' + @($products).Count + ' kayıt') -ForegroundColor Green
                } else {
                    Write-Host 'HTTP 200 geldi ancak beklenen ürün listesi alanı yok.' -ForegroundColor Yellow
                }
            } catch {
                Write-Host 'HTTP 200 geldi ancak içerik beklenen JSON biçiminde değil.' -ForegroundColor Yellow
            }
        } else {
            $body = [string]$response.Content
            if ($body -match 'Efsane|Filiz|Dost|Temel Gıda') {
                Write-Host 'Sayfa içeriğinde BİM ürün metni bulundu.' -ForegroundColor Green
            } else {
                Write-Host 'Sayfa açıldı; ancak örnek ürün metinleri içerikte bulunamadı.' -ForegroundColor Yellow
            }
        }
    }
    catch {
        $status = $null
        try {
            if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {
                $status = [int]$_.Exception.Response.StatusCode
            }
        } catch { }

        if ($status) {
            Write-Host ('HTTP: ' + $status) -ForegroundColor Red
            Write-Host 'Sunucu isteği reddetti veya erişimi kısıtladı.' -ForegroundColor Red
        } else {
            Write-Host ('İstek tamamlanamadı: ' + $_.Exception.Message) -ForegroundColor Red
        }
    }
    Write-Host ''
}

Write-Host 'Sonuçları buraya aynen yapıştır. 200/403 durumuna göre doğru entegrasyon yolunu seçelim.' -ForegroundColor Cyan
