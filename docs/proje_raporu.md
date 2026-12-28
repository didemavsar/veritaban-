# Avşar Palace Hotel — Otel Rezervasyon ve Konaklama Yönetim Sistemi

**Veritabanı Yönetim Sistemleri Dersi — Dönem Sonu Proje Raporu**

| Bilgi | Değer |
|---|---|
| **Ders Adı** | Veritabanı Yönetim Sistemleri |
| **Proje Başlığı** | Avşar Palace Hotel — Otel Rezervasyon ve Konaklama Yönetim Sistemi |
| **Öğrenci Adı Soyadı** | Didem Avşar |
| **Öğrenci Numarası** | `[Öğrenci Numaranızı Yazınız]` |
| **Grup Numarası** | Bireysel Proje |
| **Teslim Tarihi** | 29 Aralık 2026 |
| **GitHub Deposu** | https://github.com/didemavsar/veritaban- |

---

## Özet (Abstract)

Bu projede, bir otelin oda envanteri, sezonluk fiyatlandırma, misafir, personel, rezervasyon, konaklama, ek hizmet, ödeme, temizlik ve denetim süreçlerini uçtan uca yöneten ilişkisel veritabanı tabanlı bir rezervasyon ve konaklama yönetim sistemi (**Avşar Palace Hotel**) tasarlanmış ve geliştirilmiştir. Sistem; ilişkisel veritabanı olarak **MySQL 8.0 (`InnoDB`, `utf8mb4_unicode_ci`)**, arka uç uygulama katmanı olarak **Spring Boot 3.3.5 (Java 17)** ve kullanıcı arayüzü olarak **HTML5 / CSS3 / Bootstrap 5 / Chart.js** teknolojileri kullanılarak tek makine üzerinde katmanlı mimariyle hayata geçirilmiştir.

Proje kapsamında yalnızca temel CRUD işlemleri değil; veri bütünlüğünü doğrudan veritabanı motoru seviyesinde koruyan ileri veritabanı mekanizmaları incelenmiş ve uygulanmıştır. Bu kapsamda Üçüncü Normal Form (3NF) ilkelerine uygun **13 ilişkisel tablo**, çakışan rezervasyonları engelleyen ve otomatik denetim kaydı (`islem_log`) tutan **10 tetikleyici (`TRIGGER`)**, sezonluk fiyat hesaplayan **1 fonksiyon (`FUNCTION`)**, check-in/check-out ve raporlama süreçlerini yürüten **5 saklı prosedür (`STORED PROCEDURE`)**, **2 görünüm (`VIEW`)**, `ROLLBACK` mekanizmalı **transaction** yönetimi ve sorgu performansını iyileştiren **6 özel B-Tree indeks** tasarlanmıştır.

Gerçekleştirilen `EXPLAIN ANALYZE` ölçümlerinde, 200.000 satırlık rezervasyon tablosunda oda ve tarih aralığı sorgusu indekssiz **119 ms** sürerken bileşik indeks (`idx_rez_oda_tarih`) ile **0,45 ms**'ye (~264 kat hızlanma); 100.000 satırlık misafir tablosunda e-posta sorgusu **118 ms**'den **0,0376 ms**'ye (~3.138 kat hızlanma) inmiştir. Ayrıca REST API uç noktaları JWT ve BCrypt ile güvence altına alınmış, Swagger/OpenAPI 3.0 ve Postman koleksiyonu ile doğrulanmış; bonus özellik olarak asenkron Gmail SMTP bildirimi ve Chart.js grafik raporlaması eklenmiştir.

---

## 1. Giriş

Konaklama sektöründe rezervasyon, oda durumu, dinamik sezon fiyatlandırması, ek hizmet tüketimi, ödeme ve temizlik süreçlerinin manuel veya birbiriyle bağlantısız araçlarla takip edilmesi; **çifte rezervasyon (overbooking)**, hatalı faturalandırma, eksik ödeme kaydı ve izlenebilirlik kaybı gibi kritik operasyonel problemlere yol açmaktadır. Özellikle aynı odaya aynı anda birden fazla kanaldan istek geldiğinde yalnızca arayüz veya uygulama katmanındaki doğrulamalar yarış durumlarına (race condition) karşı yetersiz kalabilmektedir.

Bu projede **MySQL 8.0 (`InnoDB`)** tercih edilmesinin temel gerekçeleri; tam **ACID** transaction uyumluluğu, satır düzeyinde kilitleme (`FOR UPDATE`), gelişmiş `CHECK` kısıtları (8.0.16+), `TRIGGER`, `STORED PROCEDURE`, `FUNCTION` ve `VIEW` desteği ile `EXPLAIN ANALYZE` tabanlı gerçek zamanlı sorgu planı analiz imkânıdır. İlişkisel veritabanları bankacılık, e-ticaret, havayolu ve otel rezervasyon sistemleri gibi güçlü veri tutarlılığının zorunlu olduğu gerçek dünya alanlarında yaygın biçimde kullanılmaktadır.

Bu çalışmada cevap aranan temel teknik sorular şunlardır:
1. Çifte rezervasyon kuralı uygulama kodundan bağımsız olarak veritabanı seviyesinde nasıl garanti altına alınır?
2. Eksik ödeme veya kısıt ihlali durumunda birden fazla tabloyu etkileyen check-out işlemi atomik olarak nasıl geri alınır (`ROLLBACK`)?
3. Sezonluk fiyat değişimleri ve gelecekteki ek hizmet zamları, geçmiş konaklama faturalarını bozmadan nasıl modellenir?
4. Büyük ölçekli tablolarda uygun B-Tree indeks tasarımı sorgu maliyetini ve yanıt süresini ne ölçüde düşürür?

---

## 2. Sistem Mimarisi

Uygulama, sorumlulukların net biçimde ayrıldığı **3 katmanlı (İstemci – Uygulama/API – Veritabanı)** mimariye sahiptir. Mevcut kurulumda tüm bileşenler **tek makine / yerel ortam** üzerinde çalışmaktadır (`localhost:8080` ↔ `localhost:3306`); ancak durumsuz (stateless) JWT kimlik doğrulaması ve katmanlı REST API yapısı sayesinde sistem dağıtık/bulut ortamına kolayca taşınabilir niteliktedir.

![Sistem Mimarisi Diyagramı](./mimari_diyagrami.svg)

*Şekil 1. Avşar Palace Hotel katmanlı sistem mimarisi ve veri akış diyagramı — [`docs/mimari_diyagrami.svg`](./mimari_diyagrami.svg)*

### 2.1. Katmanlar ve Kullanılan Protokoller
- **İstemci Katmanı:** `index.html` (herkese açık arama/giriş/kayıt), `misafir.html`, `resepsiyon.html`, `yonetici.html`, Swagger UI ve Postman koleksiyonu. İletişim **HTTP/REST** protokolü üzerinden **JSON** veri formatı ve `Authorization: Bearer <JWT>` başlığı ile gerçekleştirilir.
- **Uygulama / API Katmanı (Spring Boot 3.3.5, Java 17):**
  - `security`: Stateless JWT doğrulaması (`JwtAuthFilter`, `JwtUtil`), `BCrypt` parola özetleme, `@EnableMethodSecurity` rol denetimi.
  - `controller`: `AuthController`, `GenelController`, `MisafirController`, `ResepsiyonController`, `AdminController`.
  - `service`: İş mantığı (`AuthService`, `RezervasyonService`, `KonaklamaService`, `RaporService`, `AdminService`, `@Async` çalışan `EmailService`).
  - `repository` (Spring Data JPA, `ddl-auto: none`): 13 varlık sınıfı üzerinde CRUD ve `JOIN FETCH` sorguları.
  - `dao` (`OtelProcedureDao` — `JdbcTemplate`): `CALL sp_*`, `SELECT fn_*` ve `SELECT * FROM vw_*` çağrıları.
  - `dto` & `exception`: Entity'leri dışarı açmayan Java `record` nesneleri ve `SQLSTATE '45000'` hatalarını `HTTP 409 Conflict` olarak döndüren `GlobalExceptionHandler`.
- **Veritabanı Katmanı (MySQL 8.0, `InnoDB`):** Spring Boot ile **JDBC/TCP (Port 3306)** üzerinden **HikariCP** bağlantı havuzu aracılığıyla haberleşir.
- **Harici Bildirim Servisi:** Gmail SMTP (`smtp.gmail.com:587`) ile **SMTP / STARTTLS** protokolü üzerinden asenkron hoş geldin ve rezervasyon onay e-postaları gönderilir. Kimlik bilgileri `.gitignore` kapsamındaki `backend/application-local.yml` dosyasında tutulur.

### 2.2. Rol ve Yetki Matrisi

| Rol | Erişebildiği İşlemler |
|---|---|
| **Herkese Açık** | Kayıt, giriş, oda tipleri listesi, tarih aralığına göre boş oda arama (`sp_bos_odalar`), Swagger UI |
| `MISAFIR` | Sezon fiyatı hesaplama, rezervasyon oluşturma, kendi rezervasyonlarını görüntüleme/iptal etme, geçmiş konaklamalar |
| `RESEPSIYON` | Bugünkü giriş/çıkış (`vw_bugun_giris_cikis`), bekleyen rezervasyon onayı (+e-posta), check-in, aktif konaklamalar, ek hizmet ekleme, tutar hesaplama, check-out (`sp_check_out`), oda durumları (`vw_oda_durumu`), temizlik tamamlama |
| `YONETICI` | Tüm resepsiyon yetkileri + oda tipi, oda, sezon fiyatı, ek hizmet ve personel CRUD; aylık doluluk/gelir raporu (`sp_aylik_rapor` + Chart.js) ve `islem_log` inceleme |

---

## 3. Veritabanı Tasarımı

Veritabanı betikleri `database/` klasöründe modüler olarak sunulmuştur (`01_schema.sql` – `07_index_performance.sql`). Ayrıca tüm şema, tetikleyici, prosedür, görünüm, indeks ve örnek verileri tek seferde kuran bağımsız `08_tam_kurulum.sql` betiği hazırlanmıştır.

### 3.1. Tablo Yapıları ve Kısıtlar (13 Tablo)

| # | Tablo | Önemli Sütunlar ve Kısıtlar | Satır |
|---|---|---|---|
| 1 | `oda_tipi` | `id` (PK), `ad` (UNIQUE), `kapasite` (`>0`), `aciklama`, `temel_fiyat` (`>=0`) | 3 |
| 2 | `oda` | `id` (PK), `oda_no` (UNIQUE), `kat`, `oda_tipi_id` (FK), `durum` (`bos`/`dolu`/`temizlikte`/`bakimda`) | 24 |
| 3 | `sezon_fiyati` | `id` (PK), `oda_tipi_id` (FK), `baslangic_tarihi`, `bitis_tarihi` (`>=baslangic`), `gecelik_fiyat` (`>=0`) | 18 |
| 4 | `misafir` | `id` (PK), `ad`, `soyad`, `kimlik_no` (UNIQUE), `telefon`, `eposta` (UNIQUE), `dogum_tarihi` | 50 |
| 5 | `personel` | `id` (PK), `ad`, `soyad`, `gorev` (`resepsiyon`/`kat_gorevlisi`/`yonetici`), `ise_giris_tarihi` | 8 |
| 6 | `kullanici` | `id` (PK), `kullanici_adi` (UNIQUE), `sifre_hash`, `rol` (`MISAFIR`/`RESEPSIYON`/`YONETICI`), `misafir_id` (FK NULL), `personel_id` (FK NULL), `aktif` | 3+ |
| 7 | `rezervasyon` | `id` (PK), `misafir_id` (FK), `oda_id` (FK), `giris_tarihi`, `cikis_tarihi` (`>giris`), `kisi_sayisi` (`>0`), `durum` (`beklemede`/`onayli`/`iptal`/`tamamlandi`), `olusturma_tarihi` | 507 |
| 8 | `konaklama` | `id` (PK), `rezervasyon_id` (FK UNIQUE), `gercek_giris`, `gercek_cikis` (NULL), `personel_id` (FK) | 359 |
| 9 | `ek_hizmet` | `id` (PK), `ad` (UNIQUE), `birim_fiyat` (`>=0`) | 6 |
| 10 | `konaklama_hizmeti` | `id` (PK), `konaklama_id` (FK), `ek_hizmet_id` (FK), `adet` (`>0`), `birim_fiyat` (`>=0`, snapshot), `tarih` | 358 |
| 11 | `odeme` | `id` (PK), `konaklama_id` (FK), `tutar` (`>0`), `odeme_turu` (`nakit`/`kart`), `tarih` | 354 |
| 12 | `temizlik_kaydi` | `id` (PK), `oda_id` (FK), `personel_id` (FK), `tarih`, `durum` (`planlandi`/`tamamlandi`) | 23 |
| 13 | `islem_log` | `id` (PK), `tablo_adi`, `islem_turu` (`INSERT`/`UPDATE`/`DELETE`), `kayit_id`, `detay`, `islem_zamani` | 861 |

![ER Diyagramı](./er_diyagrami.svg)

*Şekil 2. Avşar Palace Hotel ER diyagramı (3NF, 13 tablo) — [`docs/er_diyagrami.svg`](./er_diyagrami.svg)*

### 3.2. Normalizasyon Analizi (1NF → 2NF → 3NF) ve Tasarım Gerekçeleri
- **1NF:** Tüm sütunlar atomiktir; virgülle ayrılmış liste veya tekrarlayan sütun grupları (`hizmet_1`, `odeme_1` vb.) yoktur. Her tabloda `id INT AUTO_INCREMENT` birincil anahtar bulunur.
- **2NF:** Tek sütunlu yapay birincil anahtar (surrogate key) kullanıldığından kısmi fonksiyonel bağımlılık oluşamaz; `konaklama ↔ ek_hizmet` çoka-çok ilişkisi `konaklama_hizmeti` ara tablosuyla çözülmüştür.
- **3NF:** Geçişli bağımlılık yoktur. Oda kapasitesi/açıklaması/temel fiyat `oda_tipi` tablosunda, dönemsel fiyatlar `sezon_fiyati` tablosunda, kimlik doğrulama alanları özlük bilgilerinden ayrı `kullanici` tablosundadır. Rezervasyon toplam tutarı sütun olarak saklanmak yerine `fn_rezervasyon_tutari` ile dinamik hesaplanır.
- **Tarihsel Fiyat Anlık Görüntüsü (`konaklama_hizmeti.birim_fiyat`):** Geçişli bağımlılık veya gereksiz tekrar değildir; `ek_hizmet.birim_fiyat` zamlandığında geçmiş konaklama faturalarının ve gelir raporlarının değişmemesi için hizmetin eklendiği andaki fiyat snapshot olarak saklanır.
- **Partition / Sharding Değerlendirmesi:** Mevcut veri hacminde (onlarca oda, yüzlerce/binlerce rezervasyon) tek sunucu ve B-Tree indeksleme yeterli olduğundan aktif partitioning/sharding uygulanmamıştır. Çok şubeli/yıllar süren büyük ölçekte `rezervasyon` ve `islem_log` tabloları `RANGE (YEAR(giris_tarihi))` / `islem_zamani` ile bölümlendirilebilir (partitioning).

### 3.3. Tetikleyiciler, Fonksiyon, Saklı Prosedürler ve Görünümler

**Tetikleyiciler (`02_triggers.sql` — 10 adet):**
- `trg_rezervasyon_cakisma_ins` / `trg_rezervasyon_cakisma_upd`: `cikis <= giris` veya aynı odada iptal edilmemiş çakışan tarih varsa `SQLSTATE '45000'` fırlatır.
- `trg_konaklama_checkin` / `trg_konaklama_checkout`: Check-in sonrası odayı otomatik `'dolu'`, check-out sonrası odayı `'temizlikte'` ve rezervasyonu `'tamamlandi'` yapar.
- `trg_log_rezervasyon_{ins,upd,del}` ve `trg_log_odeme_{ins,upd,del}`: Değişiklikleri otomatik olarak `islem_log` tablosuna kaydeder.

**Fonksiyon ve Saklı Prosedürler (`03_procedures.sql`):**
- `fn_rezervasyon_tutari(p_oda_id, p_giris, p_cikis)`: Giriş–çıkış arasındaki her gece için ilgili `sezon_fiyati` (yoksa `temel_fiyat`) toplamını döndürür.
- `sp_bos_odalar(p_giris, p_cikis, p_oda_tipi_id)`: Bakımda olmayan ve çakışmayan odaları sezon toplam fiyatıyla listeler.
- `sp_konaklama_tutari(p_konaklama_id)`: Oda tutarı, ek hizmetler, önceki ödemeler ve kalan tutar özetini döndürür.
- `sp_aylik_rapor(p_yil, p_ay)`: Oda tipi bazında ve `GENEL TOPLAM` satırında doluluk oranı ve gelir raporu üretir.
- `sp_check_in(p_rezervasyon_id, p_personel_id)`: Tarih/durum doğrulamasından sonra transaction içinde konaklama oluşturur.
- `sp_check_out(p_konaklama_id, p_odeme_turu, p_tutar)`: `DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;` bloğu içinde satırı `FOR UPDATE` ile kilitler, `gercek_cikis = NOW()` günceller ve ödemeyi ekler. Eksik tutarda (`p_tutar < v_kalan`) `SQLSTATE '45000'` fırlatılarak tüm değişiklikler `ROLLBACK` edilir.

**Görünümler (`04_views.sql`):** `vw_bugun_giris_cikis` (`UNION ALL`) ve `vw_oda_durumu`.

### 3.4. İndeksleme ve `EXPLAIN ANALYZE` Performans Analizi

Tanımlı indeksler (`05_indexes.sql`): `idx_rez_oda_tarih (oda_id, giris_tarihi, cikis_tarihi)`, `idx_rez_giris (giris_tarihi)`, `idx_rez_cikis (cikis_tarihi)`, `idx_rez_misafir_durum (misafir_id, durum)`, `idx_odeme_tarih (tarih)`, `idx_sezon_tip_tarih (oda_tipi_id, baslangic_tarihi, bitis_tarihi)` + `UNIQUE` indeksler (`oda.oda_no`, `misafir.eposta`).

| Test Sorgusu | Boyut | İndekssiz Erişim | İndeksli Erişim | İndekssiz | İndeksli | Cost | Hızlanma |
|---|---|---|---|---|---|---|---|
| **Sorgu 1:** Oda + tarih + durum | 200.000 | `Table scan` | `Index range scan` (`idx_perf_rez_oda_tarih`) | **119 ms** | **0,45 ms** | `20130`→`390` | **~264 kat** (%99,62↓) |
| **Sorgu 2:** E-posta ile misafir | 100.000 | `Table scan` | `Index lookup` (`idx_perf_misafir_eposta`) | **118 ms** | **0,0376 ms** | `9676`→`0.35` | **~3.138 kat** (%99,97↓) |

---

## 4. Uygulama ve Kurulum

### 4.1. Kullanılan Yazılımlar ve Sürümler

| Bileşen | Teknoloji / Sürüm |
|---|---|
| İşletim Sistemi | Windows 10 / 11 (x64) |
| JDK | Oracle Java 17 (17.0.12 LTS) |
| Backend Çerçevesi | Spring Boot 3.3.5 (Web, Data JPA, Security, Validation, Mail) |
| Derleme Aracı | Apache Maven Wrapper (`mvnw.cmd` / Maven 3.9.x) |
| Veritabanı | MySQL Server 8.0.44 (`InnoDB`, `utf8mb4_unicode_ci`) & MySQL Workbench 8.0 |
| Kimlik Doğrulama | JJWT 0.12.6 (`HS256`) + BCrypt |
| API Dokümantasyonu | Springdoc OpenAPI / Swagger UI 2.6.0 & Postman v2.1.0 |
| Arayüz | HTML5, CSS3, JavaScript (Fetch API), Bootstrap 5, Chart.js |

### 4.2. Adım Adım Kurulum

**1. Depoyu Klonlama:**
```bash
git clone https://github.com/didemavsar/veritaban-.git
cd veritaban-
```

**2. Veritabanının Oluşturulması (MySQL 8.0.16+):**
```powershell
cd database
mysql -u root -p --default-character-set=utf8mb4 < 08_tam_kurulum.sql
```
*(Alternatif: `01_schema.sql` – `06_seed_data.sql` betikleri `00_hepsi.sql` ile sırasıyla veya MySQL Workbench üzerinden çalıştırılabilir.)*

**3. Yapılandırma (`backend/application-local.yml` — `.gitignore` içindedir):**
```yaml
spring:
  datasource:
    username: root
    password: "MYSQL_SIFRENIZ"
  mail:
    username: "sizinadresiniz@gmail.com"
    password: "16-haneli-google-uygulama-sifresi"
```
*(E-posta alanı boş bırakılsa dahi uygulama hatasız açılır; yalnızca e-posta gönderimi atlanıp loglanır.)*

**4. Derleme ve Çalıştırma:**
```powershell
cd backend
.\mvnw.cmd -DskipTests package
java -jar target\otel-rezervasyon-1.0.0.jar
```

**5. Erişim ve Demo Hesapları:**
- Web Arayüzü: `http://localhost:8080` | Swagger UI: `http://localhost:8080/swagger-ui.html`
- Yönetici: `admin` / `admin123` (`Didem Avşar`) | Resepsiyon: `resepsiyon` / `resepsiyon123` | Misafir: `misafir` / `misafir123`

### 4.3. Doğrulanan Test Senaryoları

| # | Senaryo | İstek / İşlem | Gerçekleşen Sonuç |
|---|---|---|---|
| 1 | Misafir kaydı + hoş geldin maili | `POST /api/auth/register` | `201 Created`, JWT token + `@Async` SMTP gönderimi |
| 2 | JWT giriş ve rol kontrolü | `POST /api/auth/login` + `GET /api/admin/rapor/aylik` | `admin=200 OK` (`Didem Avşar`), `misafir=403 Forbidden` |
| 3 | Sezon fiyatlı boş oda (`sp_bos_odalar`) | `GET /api/odalar/bos?giris=2027-01-01&cikis=2027-01-04` | `18` boş oda, standart 3 gece `7.200,00 TL` |
| 4 | Çakışma engeli (`TRIGGER`) | Aynı oda/tarihe 2. `POST /api/rezervasyonlar` | `SQLSTATE 45000` → `409 Conflict` |
| 5 | Rezervasyon onayı + onay maili | `PUT /api/resepsiyon/rezervasyonlar/{id}/onayla` | Durum `onayli`, `islem_log` kaydı + onay maili |
| 6 | Check-in (`sp_check_in` + `TRIGGER`) | `POST /api/resepsiyon/checkin/{rezervasyonId}` | `konaklama` eklendi, oda `'dolu'` |
| 7 | Eksik ödemeli check-out (`ROLLBACK`) | `POST /api/resepsiyon/konaklamalar/{id}/checkout` (`tutar=1`) | `409 Conflict`, tam `ROLLBACK`, ödeme kaydedilmedi |
| 8 | Tam ödemeli check-out + log | `POST /api/resepsiyon/konaklamalar/{id}/checkout` | `200 OK`, oda `'temizlikte'`, rez `'tamamlandi'` |
| 9 | Aylık doluluk/gelir raporu (`sp_aylik_rapor`) | `GET /api/admin/rapor/aylik?yil=2026&ay=12` | `24 oda, 136 gece, %18,28, 423.050,00 TL` + Chart.js |

---

## 5. Sonuç ve Değerlendirme

Bu proje ile klasik CRUD yapısının ötesine geçilerek, ilişkisel veritabanı motorunun sağladığı iş kuralı koruma, işlem güvenliği ve performans araçları gerçekçi bir otel otomasyon senaryosunda uçtan uca uygulanmıştır.

- **Güçlü Yönler:** Çifte rezervasyon kontrolü ve denetim loglarının doğrudan veritabanı tetikleyicileriyle garanti edilmesi; eksik ödemede atomik `ROLLBACK`; fiyat snapshot yaklaşımıyla geçmiş fatura bütünlüğü; JWT/BCrypt güvenlik katmanı; Swagger ve Postman ile doğrulanabilir REST API; `EXPLAIN ANALYZE` ile kanıtlanmış yüksek indeks hızlanması.
- **Sınırlılıklar / Zayıf Yönler:** Sistem şu an tek makine üzerinde yerel olarak çalışmaktadır; eşzamanlı yüksek trafik altında önbellek (cache) katmanı ve otomatik yedekleme/replika yapısı yoktur. Ayrıca çoklu oda rezervasyonu ve online ödeme ağ geçidi entegrasyonu mevcut kapsam dışındadır.
- **Ölçeklenebilirlik ve Geliştirme Önerileri:** Durumsuz REST API ve katmanlı mimari sayesinde sistem Docker Compose ile konteynerleştirilip bulut ortamına taşınabilir. Gelecek sürümlerde sık sorgulanan boş oda/rapor sonuçları için **Redis** önbellek katmanı, büyük log tabloları için tarih bazlı **partitioning**, okuma replikaları ve geçmiş rezervasyon verileri üzerinden iptal/doluluk tahmini yapan bir **makine öğrenmesi (ML)** modülü entegre edilebilir.

---

## 6. Akademik Kaynakça

[1] E. F. Codd, "A relational model of data for large shared data banks," *Communications of the ACM*, vol. 13, no. 6, pp. 377–387, Jun. 1970.

[2] R. Elmasri and S. B. Navathe, *Fundamentals of Database Systems*, 7th ed. Boston, MA, USA: Pearson, 2016.

[3] Oracle Corporation, *MySQL 8.0 Reference Manual*. [Online]. Available: https://dev.mysql.com/doc/refman/8.0/en/

[4] VMware / Broadcom, *Spring Boot 3.3 Reference Documentation*. [Online]. Available: https://docs.spring.io/spring-boot/index.html

[5] VMware / Broadcom, *Spring Security Reference Documentation*. [Online]. Available: https://docs.spring.io/spring-security/reference/

[6] M. Jones, J. Bradley, and N. Sakimura, "JSON Web Token (JWT)," *RFC 7519*, Internet Engineering Task Force (IETF), May 2015. [Online]. Available: https://datatracker.ietf.org/doc/html/rfc7519

[7] OpenAPI Initiative, *OpenAPI Specification v3.0.3*. [Online]. Available: https://spec.openapis.org/oas/v3.0.3.html

[8] The Bootstrap Team, *Bootstrap 5.3 Documentation*. [Online]. Available: https://getbootstrap.com/docs/5.3/

[9] Chart.js Contributors, *Chart.js Documentation*. [Online]. Available: https://www.chartjs.org/docs/latest/
