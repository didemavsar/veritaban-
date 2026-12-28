# Veritabanı Yönetim Sistemleri Dersi — Proje Raporu

Avşar Palace Hotel — Otel Rezervasyon ve Konaklama Yönetim Sistemi

| Bilgi | Değer |
|---|---|
| **Öğrenci** | Didem Avşar |
| **GitHub Deposu** | https://github.com/didemavsar/veritaban- |
| **Backend / API** | Spring Boot 3.3.5 (Java 17), Spring Security + JWT, Spring Data JPA, `JdbcTemplate`, Swagger/OpenAPI |
| **Veritabanı** | MySQL Server 8.0.45 (`InnoDB`, `utf8mb4_unicode_ci`) |
| **Frontend** | HTML5, CSS3, JavaScript, Bootstrap 5, Chart.js |
| **Bonus Özellikler** | Gerçek E-posta Bildirimi (Gmail SMTP) + Aylık Doluluk/Gelir Grafik Raporu (Chart.js) |

## 1. Proje Özeti ve Mimari

Bu proje; oda, oda tipi, sezon fiyatı, misafir, personel, rezervasyon, konaklama, ek hizmet, ödeme, temizlik ve işlem geçmişi süreçlerini yöneten ilişkisel veritabanı tabanlı otomasyon sistemidir. En kritik kural olan **aynı odanın çakışan tarihlerde iki kez rezerve edilememesi**, uygulama kodunun yanında doğrudan veritabanı seviyesinde `BEFORE INSERT` / `BEFORE UPDATE` tetikleyicileri (`TRIGGER`) ile korunur.

**Katmanlı Mimari:**
- `entity`: 13 tabloya karşılık gelen JPA varlık sınıfları.
- `repository`: CRUD ve `JOIN FETCH` sorguları için Spring Data JPA arayüzleri.
- `dao` (`OtelProcedureDao`): `CALL sp_*`, `SELECT fn_*` ve `SELECT * FROM vw_*` çağrıları için `JdbcTemplate` katmanı.
- `service`: İş mantığı (`AuthService`, `RezervasyonService`, `KonaklamaService`, `RaporService`, `AdminService`, `EmailService`).
- `controller`: REST API uç noktaları (`AuthController`, `GenelController`, `MisafirController`, `ResepsiyonController`, `AdminController`).
- `security`: Stateless JWT doğrulaması, `BCrypt` parola özetleme, `@EnableMethodSecurity` rol yetkilendirmesi.
- `dto`: Entity'leri dışarı açmayan Java `record` nesneleri.
- `exception`: `GlobalExceptionHandler` (`SQLSTATE 45000` hatalarını anlamlı mesajla `HTTP 409 Conflict` döndürür).

| Rol | Erişebildiği İşlemler |
|---|---|
| **Herkese Açık** | Kayıt, giriş, oda tipleri listesi, tarih aralığına göre boş oda arama (`sp_bos_odalar`), Swagger UI |
| `MISAFIR` | Sezon fiyatı hesaplama, rezervasyon oluşturma, kendi rezervasyonlarını görüntüleme/iptal etme, geçmiş konaklamalar |
| `RESEPSIYON` | Bugünkü giriş/çıkış (`vw_bugun_giris_cikis`), bekleyen rezervasyon onayı (+e-posta), check-in, aktif konaklamalar, ek hizmet ekleme, tutar hesaplama, check-out (`sp_check_out`), oda durumları (`vw_oda_durumu`), temizlik tamamlama |
| `YONETICI` | Tüm resepsiyon yetkileri + oda tipi, oda, sezon fiyatı, ek hizmet ve personel CRUD; aylık doluluk/gelir raporu (`sp_aylik_rapor` + Chart.js) ve `islem_log` inceleme |

## 2. Veritabanı Tasarımı ve ER Diyagramı

SQL betikleri `database/` klasöründedir: `01_schema.sql`, `02_triggers.sql`, `03_procedures.sql`, `04_views.sql`, `05_indexes.sql`, `06_seed_data.sql`, `07_index_performance.sql` (sıralı çalıştırma: `00_hepsi.sql`).

| # | Tablo | Önemli Sütunlar ve Kısıtlar | Satır |
|---|---|---|---|
| 1 | `oda_tipi` | `id` (PK), `ad` (UNIQUE), `kapasite` (`>0`), `aciklama`, `temel_fiyat` (`>=0`) | 3 |
| 2 | `oda` | `id` (PK), `oda_no` (UNIQUE), `kat`, `oda_tipi_id` (FK), `durum` (`bos`/`dolu`/`temizlikte`/`bakimda`) | 24 |
| 3 | `sezon_fiyati` | `id` (PK), `oda_tipi_id` (FK), `baslangic_tarihi`, `bitis_tarihi` (`>=baslangic`), `gecelik_fiyat` (`>=0`) | 18 |
| 4 | `misafir` | `id` (PK), `ad`, `soyad`, `kimlik_no` (UNIQUE), `telefon`, `eposta` (UNIQUE), `dogum_tarihi` | 51 |
| 5 | `personel` | `id` (PK), `ad`, `soyad`, `gorev` (`resepsiyon`/`kat_gorevlisi`/`yonetici`), `ise_giris_tarihi` | 8 |
| 6 | `kullanici` | `id` (PK), `kullanici_adi` (UNIQUE), `sifre_hash`, `rol` (`MISAFIR`/`RESEPSIYON`/`YONETICI`), `misafir_id` (FK NULL), `personel_id` (FK NULL), `aktif` | 4 |
| 7 | `rezervasyon` | `id` (PK), `misafir_id` (FK), `oda_id` (FK), `giris_tarihi`, `cikis_tarihi` (`>giris`), `kisi_sayisi` (`>0`), `durum` (`beklemede`/`onayli`/`iptal`/`tamamlandi`), `olusturma_tarihi` | 509 |
| 8 | `konaklama` | `id` (PK), `rezervasyon_id` (FK UNIQUE), `gercek_giris`, `gercek_cikis` (NULL), `personel_id` (FK) | 359 |
| 9 | `ek_hizmet` | `id` (PK), `ad` (UNIQUE), `birim_fiyat` (`>=0`) | 6 |
| 10 | `konaklama_hizmeti` | `id` (PK), `konaklama_id` (FK), `ek_hizmet_id` (FK), `adet` (`>0`), `birim_fiyat` (`>=0`, snapshot), `tarih` | 358 |
| 11 | `odeme` | `id` (PK), `konaklama_id` (FK), `tutar` (`>0`), `odeme_turu` (`nakit`/`kart`), `tarih` | 355 |
| 12 | `temizlik_kaydi` | `id` (PK), `oda_id` (FK), `personel_id` (FK), `tarih`, `durum` (`planlandi`/`tamamlandi`) | 23 |
| 13 | `islem_log` | `id` (PK), `tablo_adi`, `islem_turu` (`INSERT`/`UPDATE`/`DELETE`), `kayit_id`, `detay`, `islem_zamani` | 866 |

Örnek veri şartı: En az 20 oda (**24**), 50 misafir (**51**) ve 200 rezervasyon (**509**) şartı fazlasıyla sağlanmıştır.

![ER Diyagramı](./er_diyagrami.svg)

*Şekil 1. Avşar Palace Hotel ER Diyagramı (3NF, 13 Tablo) — [`docs/er_diyagrami.svg`](./er_diyagrami.svg)*

## 3. Normalizasyon Analizi (1NF → 2NF → 3NF)

- **1NF:** Tüm sütunlar atomiktir; virgülle ayrılmış liste veya tekrarlayan sütun grubu (ör. `hizmet_1`, `hizmet_2`, `odeme_1`) yoktur. Her tabloda `id INT AUTO_INCREMENT` PK bulunur.
- **2NF:** Tek sütunlu birincil anahtar (surrogate key) kullanıldığından kısmi fonksiyonel bağımlılık oluşamaz; `konaklama ↔ ek_hizmet` çoka-çok ilişkisi `konaklama_hizmeti` ara tablosuyla çözülmüştür.
- **3NF:** Geçişli bağımlılık yoktur; kapasite/açıklama/temel fiyat `oda_tipi` tablosunda, sezonluk fiyatlar `sezon_fiyati` tablosunda, kimlik doğrulama alanları özlük bilgilerinden ayrı `kullanici` tablosundadır. Rezervasyon toplam tutarı sütunda tutulmak yerine `fn_rezervasyon_tutari` ile dinamik hesaplanır.
- **Tarihsel Snapshot (`konaklama_hizmeti.birim_fiyat`):** Geçişli bağımlılık değildir; `ek_hizmet.birim_fiyat` zamlandığında geçmiş konaklamaların fatura ve gelir tutarlarının değişmemesi için hizmetin eklendiği andaki fiyat anlık görüntüsü (price snapshot) olarak saklanır.

## 4. Zorunlu Veritabanı Nesneleri

**4.1. Tetikleyiciler (`02_triggers.sql` — 10 Adet)**

| Tetikleyici | Olay | İşlev |
|---|---|---|
| `trg_rezervasyon_cakisma_ins` | `BEFORE INSERT ON rezervasyon` | `cikis <= giris` veya aynı odada iptal edilmemiş çakışan tarih varsa `SQLSTATE '45000'` fırlatır. |
| `trg_rezervasyon_cakisma_upd` | `BEFORE UPDATE ON rezervasyon` | Kendi satırı (`r.id <> NEW.id`) hariç tarih çakışmasını engeller. |
| `trg_konaklama_checkin` | `AFTER INSERT ON konaklama` | Check-in sonrası odayı otomatik `'dolu'` yapar. |
| `trg_konaklama_checkout` | `AFTER UPDATE ON konaklama` | `gercek_cikis` `NULL` → dolu olduğunda odayı `'temizlikte'`, rezervasyonu `'tamamlandi'` yapar. |
| `trg_log_rezervasyon_{ins,upd,del}` | `AFTER INSERT/UPDATE/DELETE ON rezervasyon` | Eski/yeni detayları `islem_log` tablosuna yazar. |
| `trg_log_odeme_{ins,upd,del}` | `AFTER INSERT/UPDATE/DELETE ON odeme` | Ödeme ekleme, güncelleme ve silme kayıtlarını `islem_log` tablosuna yazar. |

**4.2. Fonksiyon ve Saklı Prosedürler (`03_procedures.sql`)**

| Nesne | Tür | Açıklama |
|---|---|---|
| `fn_rezervasyon_tutari(p_oda_id, p_giris, p_cikis)` | Function | Giriş (dahil) – çıkış (hariç) arasındaki her gece için ilgili `sezon_fiyati` (yoksa `oda_tipi.temel_fiyat`) toplamını döndürür. |
| `sp_bos_odalar(p_giris, p_cikis, p_oda_tipi_id)` | Procedure | Bakımda olmayan ve aralıkta çakışan rezervasyonu bulunmayan odaları sezon toplam fiyatıyla listeler. |
| `sp_konaklama_tutari(p_konaklama_id)` | Procedure | Oda tutarı + ek hizmetler + önceki ödemeler + kalan tutar özetini döndürür. |
| `sp_aylik_rapor(p_yil, p_ay)` | Procedure | Oda tipi bazında ve `GENEL TOPLAM` satırında `toplam_oda`, `satilan_gece`, `kapasite_gece`, `doluluk_orani (%)`, `gelir` üretir. |
| `sp_check_in(p_rezervasyon_id, p_personel_id)` | Procedure | Tarih ve durum kontrolünden sonra transaction içinde `konaklama` oluşturur, rezervasyonu `'onayli'` yapar. |
| `sp_check_out(p_konaklama_id, p_odeme_turu, p_tutar)` | Procedure | Transaction içinde konaklamayı kapatır, ödemeyi ekler, eksik tutar kontrolü yapar, odayı `'temizlikte'` yapar. |

**4.3. Görünümler (`04_views.sql`)**
- `vw_bugun_giris_cikis`: `UNION ALL` ile bugün giriş yapacak (`GIRIS`) ve çıkış yapacak açık konaklamaları (`CIKIS`) listeler.
- `vw_oda_durumu`: Oda bazında güncel durum, son tamamlanan temizlik tarihi ve aktif konaklayan misafir adını getirir.

**4.4. Transaction ve `ROLLBACK` Mekanizması (`sp_check_out`)**
`DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;` tanımlıdır: (1) `START TRANSACTION` ile işlem başlatılır, konaklama satırı `FOR UPDATE` ile kilitlenir. (2) `konaklama.gercek_cikis = NOW()` güncellenir (tetikleyici odayı `'temizlikte'`, rezervasyonu `'tamamlandi'` yapar). (3) `odeme` tablosuna kayıt eklenir (`tutar <= 0` veya geçersiz türde `CHECK` hatası). (4) `p_tutar < v_kalan` ise `SQLSTATE '45000'` (`Odeme tutari eksik: kalan X`) fırlatılır. (5) `EXIT HANDLER` devreye girerek güncelleme, tetikleyici etkileri ve ödeme ekleme işlemini tamamen `ROLLBACK` eder.

## 5. İndeksleme ve Performans Karşılaştırması

**5.1. Tanımlı İndeksler (`05_indexes.sql`)**

| Tablo | İndeks Adı | Sütunlar | Kullanım Amacı |
|---|---|---|---|
| `rezervasyon` | `idx_rez_oda_tarih` | `(oda_id, giris_tarihi, cikis_tarihi)` | Çakışma kontrolü ve boş oda sorguları |
| `rezervasyon` | `idx_rez_giris` | `(giris_tarihi)` | Günlük giriş listesi ve aylık rapor |
| `rezervasyon` | `idx_rez_cikis` | `(cikis_tarihi)` | Günlük çıkış listesi ve aylık rapor |
| `rezervasyon` | `idx_rez_misafir_durum` | `(misafir_id, durum)` | Misafirin rezervasyon geçmişi |
| `odeme` | `idx_odeme_tarih` | `(tarih)` | Aylık gelir raporu |
| `sezon_fiyati` | `idx_sezon_tip_tarih` | `(oda_tipi_id, baslangic_tarihi, bitis_tarihi)` | Gece bazlı sezon fiyatı araması |
| `oda` | *(UNIQUE otomatik)* | `(oda_no)` | Oda numarasına göre hızlı erişim |
| `misafir` | *(UNIQUE otomatik)* | `(eposta)` | E-posta ile misafir arama ve benzersizlik |

**5.2. Gerçek `EXPLAIN ANALYZE` Ölçümü (`07_index_performance.sql`)** — Ortam: MySQL Server 8.0.45, Windows. Ana tablolar etkilenmeden **200.000** satırlık `rezervasyon_perf` ve **100.000** satırlık `misafir_perf` oluşturularak `ANALYZE TABLE` sonrası indeks öncesi/sonrası ölçülmüştür.

| Test Sorgusu | Boyut | İndekssiz Erişim | İndeksli Erişim | İndekssiz | İndeksli | Cost | Hızlanma |
|---|---|---|---|---|---|---|---|
| **Sorgu 1:** Oda + tarih + durum | 200.000 | `Table scan` | `Index range scan` (`idx_perf_rez_oda_tarih`) | **119 ms** | **0,45 ms** | `20130`→`390` | **~264 kat** (%99,62 azalma) |
| **Sorgu 2:** E-posta ile misafir | 100.000 | `Table scan` | `Index lookup` (`idx_perf_misafir_eposta`) | **118 ms** | **0,0376 ms** | `9676`→`0.35` | **~3.138 kat** (%99,97 azalma) |

Birebir `EXPLAIN ANALYZE` çıktıları:

```text
Sorgu 1 — İndekssiz:
-> Filter: ((rezervasyon_perf.oda_id = 42) and (rezervasyon_perf.durum <> 'iptal') and (rezervasyon_perf.giris_tarihi < DATE'2025-07-10') and (rezervasyon_perf.cikis_tarihi > DATE'2025-07-05'))  (cost=20130 rows=1996) (actual time=119..119 rows=0 loops=1)
    -> Table scan on rezervasyon_perf  (cost=20130 rows=199614) (actual time=0.207..105 rows=200000 loops=1)

Sorgu 1 — İndeksli (idx_perf_rez_oda_tarih):
-> Filter: (rezervasyon_perf.durum <> 'iptal')  (cost=390 rows=260) (actual time=0.45..0.45 rows=0 loops=1)
    -> Index range scan on rezervasyon_perf using idx_perf_rez_oda_tarih over (oda_id = 42 AND giris_tarihi < '2025-07-10'), with index condition: ((rezervasyon_perf.oda_id = 42) and (rezervasyon_perf.giris_tarihi < DATE'2025-07-10') and (rezervasyon_perf.cikis_tarihi > DATE'2025-07-05'))  (cost=390 rows=867) (actual time=0.198..0.198 rows=0 loops=1)

Sorgu 2 — İndekssiz:
-> Filter: (misafir_perf.eposta = 'misafir87654@ornek.com')  (cost=9676 rows=9556) (actual time=103..118 rows=1 loops=1)
    -> Table scan on misafir_perf  (cost=9676 rows=95555) (actual time=0.11..85.1 rows=100000 loops=1)

Sorgu 2 — İndeksli (idx_perf_misafir_eposta):
-> Index lookup on misafir_perf using idx_perf_misafir_eposta (eposta='misafir87654@ornek.com')  (cost=0.35 rows=1) (actual time=0.0356..0.0376 rows=1 loops=1)
```

## 6. Test Senaryoları ve Doğrulanan Sonuçlar

Tüm REST API testleri Postman koleksiyonu ([`docs/postman_collection.json`](./postman_collection.json)) ve canlı PowerShell/MySQL koşularıyla doğrulanmıştır.

| # | Senaryo | İstek / İşlem | Beklenen Sonuç | Gerçekleşen Sonuç |
|---|---|---|---|---|
| 1 | Misafir kaydı + hoş geldin e-postası | `POST /api/auth/register` | `201 Created`, JWT + e-posta | Başarılı; Gmail gelen kutusuna ulaştı |
| 2 | JWT giriş ve rol kontrolü | `POST /api/auth/login` + `GET /api/admin/rapor/aylik` (misafir token) | Giriş `200`, yetkisiz `403 Forbidden` | Başarılı (`admin=200`, `misafir=403`) |
| 3 | Sezon fiyatlı boş oda (`sp_bos_odalar`) | `GET /api/odalar/bos?giris=...&cikis=...` | Yılbaşı sezon fiyatlı boş odalar | Başarılı (standart 3 gece `7.200,00 TL`, deluxe `11.700,00 TL`) |
| 4 | Çakışma engeli (`TRIGGER`) | Aynı oda/tarihe 2. `POST /api/rezervasyonlar` | `SQLSTATE 45000` → `409 Conflict` | Başarılı (`"Bu oda secilen tarihlerde zaten rezerve edilmis"`) |
| 5 | Onay + onay e-postası (Bonus) | `PUT /api/resepsiyon/rezervasyonlar/{id}/onayla` | Durum `onayli`, `islem_log` + mail | Başarılı; onay maili Gmail gelen kutusuna ulaştı |
| 6 | Check-in (`sp_check_in` + `TRIGGER`) | `POST /api/resepsiyon/checkin/{rezervasyonId}` | `konaklama` eklenir, oda `'dolu'` | Başarılı |
| 7 | Eksik ödemeli check-out (`ROLLBACK`) | `POST /api/resepsiyon/konaklamalar/358/checkout` (`tutar=1`) | `409 Conflict`, tam `ROLLBACK` | Başarılı (`"Odeme tutari eksik: kalan 4600.00"`; aktif sayısı `5` kaldı, `1 TL` kaydedilmedi) |
| 8 | Tam ödemeli check-out + log | `POST /api/resepsiyon/konaklamalar/358/checkout` (`tutar=4600`) | `200 OK`, oda `'temizlikte'`, rez `'tamamlandi'`, `islem_log` | Başarılı (`odeme` tek satır: `4600.00 TL kart`) |
| 9 | Aylık rapor (`sp_aylik_rapor`) | `GET /api/admin/rapor/aylik?yil=2026&ay=12` | 3 oda tipi + `GENEL TOPLAM` + Chart.js | Başarılı (`24 oda, 141/744 gece, %18,95, 294.750,00 TL`) |

## 7. Bonus Özellikler (+10 Puan)

1. **Gerçek E-posta Bildirimi:** `spring-boot-starter-mail` ve asenkron `@Async` çalışan `EmailService` ile misafir kaydında ve rezervasyon onayında Gmail SMTP üzerinden gerçek e-posta gönderilir. SMTP kimlik bilgileri `.gitignore` kapsamındaki `backend/application-local.yml` dosyasında tutulur; GitHub'a gönderilmez.
2. **Raporların Grafikle Gösterimi:** Yönetici panelindeki aylık rapor verileri **Chart.js** ile oda tipi bazında **Doluluk Oranı (%)** ve **Gelir Dağılımı (TL)** çubuk grafikleri olarak görselleştirilir.
