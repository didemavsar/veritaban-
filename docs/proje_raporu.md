# Avşar Palace Hotel - Otel Rezervasyon ve Konaklama Yönetim Sistemi

**Veritabanı Yönetim Sistemleri Dersi - Dönem Sonu Proje Raporu**

| Bilgi | Değer |
|---|---|
| Ders Adı | Veritabanı Yönetim Sistemleri |
| Proje Adı | Avşar Palace Hotel - Otel Rezervasyon ve Konaklama Yönetim Sistemi |
| Öğrenci | Didem Avşar |
| Öğrenci No | 445868 |
| Grup | Bireysel |
| Teslim Tarihi | 29 Aralık 2026 |
| GitHub | https://github.com/didemavsar/veritaban- |

---

## Özet

Bu projede bir oteldeki oda, oda tipi, sezon fiyatı, misafir, personel, rezervasyon, konaklama, ek hizmet, ödeme, temizlik ve işlem log kayıtlarını yöneten bir otomasyon sistemi (Avşar Palace Hotel) geliştirdim. Veritabanı olarak **MySQL 8.0 (InnoDB, utf8mb4)**, backend için **Spring Boot 3.3.5 (Java 17)** ve arayüz için **HTML, CSS, JavaScript, Bootstrap 5 ve Chart.js** kullandım.

Projenin asıl odağı sadece veri ekle/sil/güncelle yapmak değil, iş kurallarını doğrudan veritabanı tarafında korumaktı. Bunun için 3NF'e uygun **13 tablo**, çakışan rezervasyonları engelleyen ve log tutan **10 trigger**, gece bazında sezon fiyatı hesaplayan **1 fonksiyon**, check-in / check-out ve raporlama için **5 stored procedure**, **2 view**, eksik ödemede tüm işlemi geri alan **ROLLBACK**'li transaction ve sorguları hızlandıran **6 indeks** hazırladım.

`EXPLAIN ANALYZE` testlerinde 200.000 satırlık rezervasyon tablosunda oda+tarih sorgusu indekssiz **119 ms** sürerken indeksle **0,45 ms**'ye indi. 100.000 satırlık misafir tablosunda e-posta sorgusu da **118 ms**'den **0,0376 ms**'ye düştü. Giriş ve yetkilendirme JWT ve BCrypt ile yapıldı; bonus olarak Gmail SMTP ile kayıt/onay maili ve Chart.js aylık grafik raporu eklendi.

---

## 1. Giriş

Otellerde rezervasyonlar, oda durumları, sezonluk fiyatlar, ek hizmetler, ödemeler ve temizlik işleri ayrı ayrı veya elle takip edildiğinde aynı odaya aynı tarihte iki kez rezervasyon verilmesi (çifte rezervasyon), fiyat karışıklıkları ve eksik ödeme kayıtları sıkça yaşanıyor. Sadece arayüzde ya da Java kodunda kontrol yapmak, veritabanına doğrudan ekleme yapıldığında veya aynı anda iki istek geldiğinde yeterli olmuyor.

Bu yüzden projede **MySQL 8.0 (InnoDB)** seçtim. InnoDB; transaction (ACID), satır kilitleme (`FOR UPDATE`), `CHECK` kısıtları, trigger, stored procedure, function ve view desteği sunuyor. Ayrıca `EXPLAIN ANALYZE` ile yazdığım indekslerin gerçekten ne kadar hızlandırdığını ölçebildim. İlişkisel veritabanları rezervasyon sistemleri, bankacılık ve e-ticaret gibi veri tutarlılığının önemli olduğu her alanda kullanılıyor.

Bu projede özellikle şu sorulara uygulamalı olarak cevap aradım:
1. Aynı odanın çakışan tarihlerde iki kez rezerve edilmesini veritabanı seviyesinde nasıl engelleriz?
2. Eksik ödeme girildiğinde check-out sırasında yapılan tüm değişiklikleri nasıl geri alırız (`ROLLBACK`)?
3. Ek hizmet fiyatları sonradan değişirse eski konaklama faturalarının bozulmamasını nasıl sağlarız?
4. Tablo büyüdüğünde doğru indeksler sorgu süresini ne kadar azaltıyor?

---

## 2. Sistem Mimarisi

Proje 3 katmanlı olarak çalışıyor: **İstemci (Tarayıcı) - Backend (Spring Boot REST API) - Veritabanı (MySQL 8.0)**. Şu an kendi bilgisayarımda tek makine üzerinde (`localhost:8080` ve `localhost:3306`) çalışıyor.

![Sistem Mimarisi Diyagramı](./mimari_diyagrami.svg)

*Şekil 1. Sistem mimarisi diyagramı (`docs/mimari_diyagrami.svg`)*

### 2.1. Katmanlar ve Haberleşme
- **Arayüz (İstemci):** `index.html` (boş oda arama, giriş, kayıt), `misafir.html`, `resepsiyon.html`, `yonetici.html` ve test için Swagger UI / Postman. Backend ile **HTTP/REST** üzerinden JSON ve `Bearer JWT` token ile konuşur.
- **Güvenlik:** Spring Security, `JwtAuthFilter`, `JwtUtil`, şifreler için `BCrypt` ve rol bazlı yetki kontrolü (`@EnableMethodSecurity`).
- **Controller ve Hata Yönetimi:** `AuthController`, `GenelController`, `MisafirController`, `ResepsiyonController`, `AdminController`. `GlobalExceptionHandler`, trigger veya prosedürden gelen `SQLSTATE '45000'` hatalarını `HTTP 409 Conflict` olarak arayüze anlaşılır mesajla döner.
- **Service ve DTO:** İş kuralları `AuthService`, `RezervasyonService`, `KonaklamaService`, `RaporService`, `AdminService` ve `@Async` çalışan `EmailService` içinde yer alır.
- **Veritabanı Erişimi:** Normal CRUD işlemleri için 13 entity/repository (Spring Data JPA, `ddl-auto: none`), stored procedure / function / view çağrıları için ise `OtelProcedureDao` (`JdbcTemplate`) kullandım. MySQL bağlantısı **JDBC/TCP (port 3306)** üzerinden HikariCP havuzuyla yapılır.
- **E-posta Bildirimi:** Gmail SMTP (`smtp.gmail.com:587`, STARTTLS) ile kayıt olunca hoş geldin maili, rezervasyon onaylanınca onay maili gider. Gmail şifresi `.gitignore` içindeki `backend/application-local.yml` dosyasında tutulur.

### 2.2. Roller ve Yetkiler

| Rol | Yapabildiği İşlemler |
|---|---|
| Herkese Açık | Kayıt, giriş, oda tiplerini görme, tarih seçip boş oda arama (`sp_bos_odalar`), Swagger UI |
| `MISAFIR` | Fiyat hesaplama, rezervasyon yapma, kendi rezervasyonlarını görme/iptal etme, geçmiş konaklamalar |
| `RESEPSIYON` | Bugün giriş/çıkış (`vw_bugun_giris_cikis`), rezervasyon onaylama (+mail), check-in, aktif konaklamalar, ek hizmet ekleme, tutar hesaplama, check-out (`sp_check_out`), oda durumları ve temizlik tamamlama |
| `YONETICI` | Resepsiyonun tüm işlemleri + oda tipi, oda, sezon fiyatı, ek hizmet ve personel yönetimi; aylık doluluk/gelir raporu (`sp_aylik_rapor` + Chart.js) ve `islem_log` inceleme |

---

## 3. Veritabanı Tasarımı

SQL dosyaları `database/` klasöründe sırayla duruyor (`01_schema.sql` - `07_index_performance.sql`). Hepsini tek seferde kurmak isteyenler için `08_tam_kurulum.sql` dosyasını da ekledim. Veritabanında **24 oda**, **50 misafir** ve **507 rezervasyon** bulunuyor.

### 3.1. Tablolar (13 Tablo)

| # | Tablo | Alanlar ve Kısıtlar | Satır |
|---|---|---|---|
| 1 | `oda_tipi` | `id` (PK), `ad` (UNIQUE), `kapasite` (>0), `aciklama`, `temel_fiyat` (>=0) | 3 |
| 2 | `oda` | `id` (PK), `oda_no` (UNIQUE), `kat`, `oda_tipi_id` (FK), `durum` (bos/dolu/temizlikte/bakimda) | 24 |
| 3 | `sezon_fiyati` | `id` (PK), `oda_tipi_id` (FK), `baslangic_tarihi`, `bitis_tarihi` (>=baslangic), `gecelik_fiyat` (>=0) | 18 |
| 4 | `misafir` | `id` (PK), `ad`, `soyad`, `kimlik_no` (UNIQUE), `telefon`, `eposta` (UNIQUE), `dogum_tarihi` | 50 |
| 5 | `personel` | `id` (PK), `ad`, `soyad`, `gorev` (resepsiyon/kat_gorevlisi/yonetici), `ise_giris_tarihi` | 8 |
| 6 | `kullanici` | `id` (PK), `kullanici_adi` (UNIQUE), `sifre_hash`, `rol`, `misafir_id` (FK NULL), `personel_id` (FK NULL), `aktif` | 3+ |
| 7 | `rezervasyon` | `id` (PK), `misafir_id` (FK), `oda_id` (FK), `giris_tarihi`, `cikis_tarihi` (>giris), `kisi_sayisi` (>0), `durum` | 507 |
| 8 | `konaklama` | `id` (PK), `rezervasyon_id` (FK UNIQUE), `gercek_giris`, `gercek_cikis` (NULL), `personel_id` (FK) | 359 |
| 9 | `ek_hizmet` | `id` (PK), `ad` (UNIQUE), `birim_fiyat` (>=0) | 6 |
| 10 | `konaklama_hizmeti` | `id` (PK), `konaklama_id` (FK), `ek_hizmet_id` (FK), `adet` (>0), `birim_fiyat` (>=0, snapshot), `tarih` | 358 |
| 11 | `odeme` | `id` (PK), `konaklama_id` (FK), `tutar` (>0), `odeme_turu` (nakit/kart), `tarih` | 354 |
| 12 | `temizlik_kaydi` | `id` (PK), `oda_id` (FK), `personel_id` (FK), `tarih`, `durum` (planlandi/tamamlandi) | 23 |
| 13 | `islem_log` | `id` (PK), `tablo_adi`, `islem_turu` (INSERT/UPDATE/DELETE), `kayit_id`, `detay`, `islem_zamani` | 861 |

![ER Diyagramı](./er_diyagrami.svg)

*Şekil 2. Veritabanı ER diyagramı (`docs/er_diyagrami.svg`)*

### 3.2. Normalizasyon (1NF -> 2NF -> 3NF)
- **1NF:** Bütün sütunlar tek değer tutuyor; virgülle ayrılmış alan veya `hizmet_1`, `hizmet_2` gibi tekrarlayan sütunlar yok. Her tabloda `id AUTO_INCREMENT` birincil anahtar var.
- **2NF:** Tek sütunlu birincil anahtar (`id`) kullandığım için kısmi bağımlılık oluşmuyor. Konaklama ile ek hizmet arasındaki çoka-çok ilişki `konaklama_hizmeti` tablosuyla kuruldu.
- **3NF:** Oda özellikleri/temel fiyatı `oda_tipi` tablosunda, dönemsel fiyatlar `sezon_fiyati` tablosunda, giriş bilgileri de `kullanici` tablosunda ayrı tutuldu. Rezervasyon toplam tutarını sütunda tutmak yerine `fn_rezervasyon_tutari` fonksiyonuyla anlık hesaplıyorum.
- **Fiyat Snapshot Notu (`konaklama_hizmeti.birim_fiyat`):** Bu alanı bilerek ekledim. İleride kahvaltı ya da spa ücreti zamlandığında geçmiş konaklamaların fatura ve gelir hesapları bozulmasın diye hizmet eklendiği andaki fiyat kopyalanarak saklanıyor.
- **Partition / Sharding:** Şu anki veri boyutunda tek sunucu ve indeksler yeterli olduğu için partitioning yapmadım. Veri çok büyürse `rezervasyon` ve `islem_log` tabloları yıla göre bölünebilir.

### 3.3. Trigger'lar (`02_triggers.sql` - 10 Adet)
- `trg_rezervasyon_cakisma_ins` / `trg_rezervasyon_cakisma_upd`: Çıkış <= giriş ise veya aynı odada iptal edilmemiş çakışan tarih varsa `SQLSTATE '45000'` hatası verir.
- `trg_konaklama_checkin` / `trg_konaklama_checkout`: Check-in yapıldığında odayı `dolu`, check-out yapıldığında odayı `temizlikte` ve rezervasyonu `tamamlandi` yapar.
- `trg_log_rezervasyon_{ins,upd,del}` ve `trg_log_odeme_{ins,upd,del}`: Rezervasyon ve ödeme tablolarındaki ekleme, güncelleme ve silme işlemlerini otomatik `islem_log` tablosuna yazar.

### 3.4. Fonksiyon, Prosedürler (`03_procedures.sql`) ve View'lar (`04_views.sql`)
- `fn_rezervasyon_tutari(oda, giris, cikis)`: Her gece için varsa `sezon_fiyati`, yoksa `temel_fiyat` alıp toplar.
- `sp_bos_odalar(giris, cikis, tip)`: Bakımda olmayan ve çakışmayan odaları sezonluk toplam fiyatlarıyla listeler.
- `sp_konaklama_tutari(konaklama_id)`: Oda ücreti, ek hizmetler, ödenen tutar ve kalan borcu döner.
- `sp_aylik_rapor(yil, ay)`: Oda tipi bazında ve genel toplamda doluluk (%) ve gelir hesabı yapar.
- `sp_check_in(rez_id, personel_id)`: Tarih ve durum kontrolü yapıp transaction içinde `konaklama` kaydı açar.
- `sp_check_out(kon_id, tur, tutar)`: Transaction içinde satırı `FOR UPDATE` ile kilitler, çıkışı işler ve ödemeyi ekler. Girilen tutar kalan borçtan azsa `SQLSTATE '45000'` fırlatır ve `EXIT HANDLER` sayesinde tüm işlem `ROLLBACK` edilir.
- `vw_bugun_giris_cikis` ve `vw_oda_durumu`: Günlük giriş/çıkış ve güncel oda/temizlik durumlarını tek sorguda gösterir.

### 3.5. İndeksler ve `EXPLAIN ANALYZE` Sonuçları
`05_indexes.sql` içinde `idx_rez_oda_tarih`, `idx_rez_giris`, `idx_rez_cikis`, `idx_rez_misafir_durum`, `idx_odeme_tarih` ve `idx_sezon_tip_tarih` indeksleri tanımlı. Asıl tabloları bozmadan 200.000 satırlık `rezervasyon_perf` ve 100.000 satırlık `misafir_perf` tabloları açıp indeks öncesi ve sonrası ölçüm aldım (`07_index_performance.sql`):

| Test Sorgusu | Satır Sayısı | İndekssiz | İndeksli | Süre (Önce -> Sonra) | Cost | Hızlanma |
|---|---|---|---|---|---|---|
| Sorgu 1: Oda + tarih + durum | 200.000 | Table scan | Index range scan | 119 ms -> 0,45 ms | 20130 -> 390 | ~264 kat |
| Sorgu 2: E-posta ile misafir | 100.000 | Table scan | Index lookup | 118 ms -> 0,0376 ms | 9676 -> 0.35 | ~3.138 kat |

---

## 4. Uygulama ve Kurulum

### 4.1. Kullanılan Programlar ve Sürümler
- Windows 10/11 (x64)
- Java 17 (17.0.12 LTS)
- Spring Boot 3.3.5 (Web, Data JPA, Security, Validation, Mail)
- Maven Wrapper (`mvnw.cmd`)
- MySQL Server 8.0.44 (`InnoDB`, `utf8mb4_unicode_ci`) ve MySQL Workbench 8.0
- JJWT 0.12.6, BCrypt, Springdoc OpenAPI / Swagger UI 2.6.0, Postman v2.1.0
- HTML5, CSS3, JavaScript, Bootstrap 5, Chart.js

### 4.2. Kurulum Adımları
```powershell
# 1) Depoyu indir ve veritabanini kur
git clone https://github.com/didemavsar/veritaban-.git
cd veritaban-\database
mysql -u root -p --default-character-set=utf8mb4 < 08_tam_kurulum.sql

# 2) backend/application-local.yml dosyasini olustur (.gitignore icindedir)
spring:
  datasource:
    username: root
    password: "MYSQL_SIFRENIZ"
  mail:
    username: sizinadresiniz@gmail.com
    password: "16-haneli-google-uygulama-sifresi"

# 3) Derle ve calistir
cd ..\backend
.\mvnw.cmd -DskipTests package
java -jar target\otel-rezervasyon-1.0.0.jar
```

- Web Arayüzü: `http://localhost:8080`
- Swagger UI: `http://localhost:8080/swagger-ui.html`
- Demo Hesapları: `admin / admin123` (Didem Avşar), `resepsiyon / resepsiyon123`, `misafir / misafir123`

### 4.3. Test Sonuçları

| # | Senaryo | İstek / İşlem | Sonuç |
|---|---|---|---|
| 1 | Misafir kaydı + hoş geldin maili | `POST /api/auth/register` | 201 Created, JWT + SMTP mail |
| 2 | Giriş ve rol kontrolü | `POST /api/auth/login` + `GET /api/admin/rapor/aylik` | admin=200 OK, misafir=403 Forbidden |
| 3 | Sezon fiyatlı boş oda | `GET /api/odalar/bos?giris=2027-01-01&cikis=2027-01-04` | 18 boş oda, standart 3 gece 7.200,00 TL |
| 4 | Çakışma engeli (trigger) | Aynı oda/tarihe 2. `POST /api/rezervasyonlar` | SQLSTATE 45000 -> 409 Conflict |
| 5 | Rezervasyon onayı + mail | `PUT /api/resepsiyon/rezervasyonlar/{id}/onayla` | Durum onayli, `islem_log` + onay maili |
| 6 | Check-in (`sp_check_in`) | `POST /api/resepsiyon/checkin/{rezervasyonId}` | konaklama eklendi, oda `dolu` |
| 7 | Eksik ödeme (`ROLLBACK`) | `POST /api/resepsiyon/konaklamalar/{id}/checkout` (tutar=1) | 409 Conflict, tüm işlem geri alındı |
| 8 | Tam ödemeli check-out | `POST /api/resepsiyon/konaklamalar/{id}/checkout` | 200 OK, oda `temizlikte`, rez `tamamlandi` |
| 9 | Aylık rapor (`sp_aylik_rapor`) | `GET /api/admin/rapor/aylik?yil=2026&ay=12` | 24 oda, 136 gece, %18,28, 423.050,00 TL |

---

## 5. Sonuç ve Değerlendirme

Bu projeyle otel rezervasyon ve konaklama sürecini çalışan bir web uygulaması ve ilişkisel veritabanı ile tamamladım. Çifte rezervasyon kontrolü ve işlem loglarını doğrudan veritabanı trigger'larına bağlamak, eksik ödemede `ROLLBACK` kullanmak ve fiyat snapshot yapısıyla geçmiş faturaları korumak projenin en güçlü yanları oldu. Ayrıca `EXPLAIN ANALYZE` testi indekslerin büyük tablolarda ne kadar büyük fark yarattığını net şekilde gösterdi.

Eksik kalan veya geliştirilebilecek kısımlar olarak; sistem şu an tek bilgisayarda yerel çalışıyor, yoğun trafik için cache (ör. Redis) veya otomatik yedekleme kurulu değil. Tek rezervasyonda birden fazla oda seçme ve gerçek sanal POS entegrasyonu da ileride eklenebilir. İleride Docker ile paketlenip bir sunucuya taşınmaya uygun bir yapıda hazırlandı.
