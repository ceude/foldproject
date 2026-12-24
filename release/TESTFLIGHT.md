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

## 5. Yayından önce
- `release/privacy.html` dosyasını `https://cudlabs.com/foldsmith/privacy` adresine koy. Uygulama bu adresi açıyor.
- Gizlilik anketi: **Veri toplanmıyor**.
- En az üç şablonu gerçekten yazdır, kes, katla: hediye kutusu, karton kutu, yastık kutu. Sayfadaki 50 mm cetveli ölç.
- Bir SVG'yi Cricut Design Space'te ya da bir DXF'yi Silhouette Studio'da aç, ölçüsünü kontrol et.
- Eski bir iPhone'da kutuyu çevir: akıcı mı?
- Almanca, Fransızca, İspanyolca, Japonca ve Korece metinleri mümkünse o dili konuşan birine okut.
