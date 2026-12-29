# App Store metinleri

7 dilin metinleri `release/store/` klasöründe, dil başına bir dosya (ad, alt başlık, anahtar kelimeler, tanıtım, açıklama). Değiştirmek için `python3 release/store/make.py`; Apple'ın karakter sınırlarını da denetler.

**Kategori:** Grafik ve Tasarım; ikinci kategori: Yaşam Tarzı
**IAP:** Full version / All boxes, SVG and DXF files

## Fiyatlar (com.ceude.foldsmith.full)
Temel ülke: Almanya, 4,99 € (29.12.2026'ya kadar 8,99 €). Fiyatlar `release/store/prices.json` dosyasında; GitHub'daki "App Store" işinin `newprices` seçeneği girer ve geri okuyup denetler, `prices` yalnızca okur. Dosyada olmayan ülkeleri Apple Almanya'dan çevirir.

| Ülke | Fiyat | Apple'ın bildirdiği pay |
|---|---|---|
| Almanya | 4,99 € | 3,10 € |
| ABD | $4.99 | $3.50 |
| Birleşik Krallık | £4.49 | £2.60 |
| İspanya, İtalya, Portekiz, Yunanistan | 3,99 € | 2,38–2,43 € |
| Polonya | 14,99 zł | 9,02 zł |
| Türkiye | ₺99,99 | ₺56,87 |
| Brezilya | R$ 14,90 | R$ 9,11 |
| Meksika | $49 | $29.57 |
| Hindistan | ₹199 | ₹118.05 |
| Japonya | ¥600 | ¥382 |
| Güney Kore | ₩6,000 | ₩3,818 |

## Gelir hesabı
Apple'ın bildirdiği paya göre Almanya'da satış başına 3,10 € kalır. Ayda 50–100 € için 17–33 satış gerekir. Bu bir tahmin değil, bölme işlemi. Pay, ABD'de fiyatın %70'i: Small Business Program'a (komisyon %15) kayıt varsa satış başına daha çok kalır, kayıt App Store Connect'te denetlenmeli.
