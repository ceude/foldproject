# Foldsmith: GitHub → TestFlight

Xcode projesi hazır, şema paylaşımlı, paket bağımlılığı yok. Uygulama GitHub'daki Mac'te Xcode 26.6 ile derleniyor, iPhone ve iPad simülatörlerinde açılıyor.

## 1. GitHub
1. Kod `ceude/foldproject` reposunda, `main` dalında.
2. Actions → **Screens** → Run workflow: testleri çalıştırır, uygulamayı Xcode'la derler ve simülatör görüntülerini `ci-screens` dalına koyar. Derleme hatası varsa burada görünür.
   - Repo herkese açık olduğu için macOS dakikaları ücretsizdir.

## 2. App Store Connect'te uygulamayı aç
1. Uygulamalar → **+** → Yeni Uygulama
2. Ad: `Foldsmith: Box Templates`, dil: İngilizce (ABD), paket kimliği: `com.ceude.foldsmith`, SKU: `com.ceude.foldsmith`
   - Paket kimliği listede yoksa: developer.apple.com → Identifiers → **+** → App IDs → `com.ceude.foldsmith`.
   - Ad alınmışsa burada anlaşılır. O zaman birlikte yeni ad seçeriz.

## 3. Yükleme
**Xcode Cloud:** Mac'te `Foldsmith.xcodeproj` aç → Product → Xcode Cloud → Create Workflow → Archive (iOS) + TestFlight (Internal). İlk kurulum yalnızca Xcode'dan açılır, sonra her push kendiliğinden yüklenir.

**Mac yoksa GitHub Actions:** Bagsmith'teki üç gizli değeri (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`) bu repoya da ekle: Settings → Secrets and variables → Actions. Sonra Actions → **TestFlight** → Run workflow. Kod göndermek tek başına hiçbir şey başlatmaz, süre harcamaz.

## 4. Uygulama içi satın alma
App Store Connect → Foldsmith → In-App Purchases → **+**
- Tür: **Non-Consumable**, ürün kimliği: `com.ceude.foldsmith.full` (birebir aynı)
- Fiyat: 8,99 €, Family Sharing: kapalı (açılırsa bir daha kapatılamaz)
- Görünen ad, açıklama ve ülke fiyatları: `release/STORE.md`

## 5. App Store sayfası
Actions → **App Store** → Run workflow:
- `check`: sayfada ne var, ne eksik, onu yazar. Hiçbir şeyi değiştirmez.
- `screens`: simülatörde ham ekranları çeker, `store-raw-phone` ve `store-raw-pad` dallarına koyar. `tr:shelf` yazılırsa yalnızca o ekranı çeker.
- `fill`: metinleri, `store` dalındaki görselleri ve en yeni sürümü sayfaya koyar. İncelemeye hiçbir zaman göndermez.

- `art`: sayfanın üst görselini (header) ve arama sonucu görselini 7 dile koyar.

Bu ikisi böyle çıkar: `foldtool store <klasör>`, sonra `node release/store/creative.js <klasör> <çıktı>`. Ekran görselleri ham ekranlardan böyle çıkar: `node release/store/pictures.js <ham ekranlar> <çıktı> [diller]`. Metinler `release/store/make.py` içinde.

Yalnızca App Store Connect sitesinde yapılabilenler:
- Sürüm 1.0 → App Review Information: ad, telefon, e-posta
- App Privacy: **Veri toplanmıyor**
- Sürüm 1.0 → In-App Purchases and Subscriptions: `Full version` ekle (ilk satın alma sürümle birlikte incelenir)
- Add for Review → Submit

## 6. Yayından önce
- Gizlilik sayfası `ceude/cudlabs-site` reposunda, `foldsmith/privacy/`. Uygulama `https://cudlabs.com/foldsmith/privacy` adresini açıyor.
- En az üç şablonu gerçekten yazdır, kes, katla: hediye kutusu, karton kutu, yastık kutu. Sayfadaki 50 mm cetveli ölç.
- Bir SVG'yi Cricut Design Space'te ya da bir DXF'yi Silhouette Studio'da aç, ölçüsünü kontrol et.
- Eski bir iPhone'da kutuyu çevir: akıcı mı?
- Almanca, Fransızca, İspanyolca, Japonca ve Korece metinleri mümkünse o dili konuşan birine okut.
