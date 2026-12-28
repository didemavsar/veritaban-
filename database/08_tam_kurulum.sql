-- ============================================================================
-- Avsar Palace Hotel - Otel Rezervasyon ve Konaklama Yonetim Sistemi
-- 08_tam_kurulum.sql - Tek dosyada eksiksiz kurulum betigi (Didem Avsar)
-- Icerik: 01_schema + 02_triggers + 03_procedures + 04_views + 05_indexes + 06_seed_data
-- Kullanim: mysql -u root -p --default-character-set=utf8mb4 < 08_tam_kurulum.sql
-- Veya MySQL Workbench icinde acip tumunu calistirin (Ctrl+Shift+Enter).
-- ============================================================================


-- ############################################################################
-- KAYNAK: 01_schema.sql
-- ############################################################################

-- ============================================================================
-- Otel Rezervasyon ve Konaklama Yonetim Sistemi
-- 01_schema.sql - Veritabani ve tablo tanimlari (3NF, InnoDB, utf8mb4)
-- ============================================================================

DROP DATABASE IF EXISTS otel_db;
CREATE DATABASE otel_db
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE otel_db;

-- 1. Oda Tipi (standart, deluxe, suit)
CREATE TABLE oda_tipi (
    id INT AUTO_INCREMENT PRIMARY KEY,
    ad VARCHAR(50) NOT NULL UNIQUE,
    kapasite INT NOT NULL,
    aciklama VARCHAR(255),
    temel_fiyat DECIMAL(10, 2) NOT NULL,
    CONSTRAINT chk_oda_tipi_kapasite CHECK (kapasite > 0),
    CONSTRAINT chk_oda_tipi_fiyat CHECK (temel_fiyat >= 0)
) ENGINE=InnoDB;

-- 2. Oda
CREATE TABLE oda (
    id INT AUTO_INCREMENT PRIMARY KEY,
    oda_no VARCHAR(10) NOT NULL UNIQUE,
    kat INT NOT NULL,
    oda_tipi_id INT NOT NULL,
    durum VARCHAR(20) NOT NULL DEFAULT 'bos',
    CONSTRAINT fk_oda_tipi FOREIGN KEY (oda_tipi_id) REFERENCES oda_tipi(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_oda_durum CHECK (durum IN ('bos', 'dolu', 'temizlikte', 'bakimda'))
) ENGINE=InnoDB;

-- 3. Sezon Fiyati
CREATE TABLE sezon_fiyati (
    id INT AUTO_INCREMENT PRIMARY KEY,
    oda_tipi_id INT NOT NULL,
    baslangic_tarihi DATE NOT NULL,
    bitis_tarihi DATE NOT NULL,
    gecelik_fiyat DECIMAL(10, 2) NOT NULL,
    CONSTRAINT fk_sezon_oda_tipi FOREIGN KEY (oda_tipi_id) REFERENCES oda_tipi(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_sezon_tarih CHECK (bitis_tarihi >= baslangic_tarihi),
    CONSTRAINT chk_sezon_fiyat CHECK (gecelik_fiyat >= 0)
) ENGINE=InnoDB;

-- 4. Misafir
CREATE TABLE misafir (
    id INT AUTO_INCREMENT PRIMARY KEY,
    ad VARCHAR(60) NOT NULL,
    soyad VARCHAR(60) NOT NULL,
    kimlik_no VARCHAR(20) NOT NULL UNIQUE,
    telefon VARCHAR(20) NOT NULL,
    eposta VARCHAR(100) NOT NULL UNIQUE,
    dogum_tarihi DATE
) ENGINE=InnoDB;

-- 5. Personel
CREATE TABLE personel (
    id INT AUTO_INCREMENT PRIMARY KEY,
    ad VARCHAR(60) NOT NULL,
    soyad VARCHAR(60) NOT NULL,
    gorev VARCHAR(30) NOT NULL,
    ise_giris_tarihi DATE NOT NULL,
    CONSTRAINT chk_personel_gorev CHECK (gorev IN ('resepsiyon', 'kat_gorevlisi', 'yonetici'))
) ENGINE=InnoDB;

-- 6. Kullanici (giris bilgileri ve rol bazli yetkilendirme)
CREATE TABLE kullanici (
    id INT AUTO_INCREMENT PRIMARY KEY,
    kullanici_adi VARCHAR(50) NOT NULL UNIQUE,
    sifre_hash VARCHAR(100) NOT NULL,
    rol VARCHAR(20) NOT NULL,
    misafir_id INT NULL,
    personel_id INT NULL,
    aktif TINYINT(1) NOT NULL DEFAULT 1,
    CONSTRAINT fk_kullanici_misafir FOREIGN KEY (misafir_id) REFERENCES misafir(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_kullanici_personel FOREIGN KEY (personel_id) REFERENCES personel(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT chk_kullanici_rol CHECK (rol IN ('MISAFIR', 'RESEPSIYON', 'YONETICI'))
) ENGINE=InnoDB;

-- 7. Rezervasyon
CREATE TABLE rezervasyon (
    id INT AUTO_INCREMENT PRIMARY KEY,
    misafir_id INT NOT NULL,
    oda_id INT NOT NULL,
    giris_tarihi DATE NOT NULL,
    cikis_tarihi DATE NOT NULL,
    kisi_sayisi INT NOT NULL,
    durum VARCHAR(20) NOT NULL DEFAULT 'beklemede',
    olusturma_tarihi DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_rez_misafir FOREIGN KEY (misafir_id) REFERENCES misafir(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_rez_oda FOREIGN KEY (oda_id) REFERENCES oda(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_rez_tarih CHECK (cikis_tarihi > giris_tarihi),
    CONSTRAINT chk_rez_kisi CHECK (kisi_sayisi > 0),
    CONSTRAINT chk_rez_durum CHECK (durum IN ('beklemede', 'onayli', 'iptal', 'tamamlandi'))
) ENGINE=InnoDB;

-- 8. Konaklama (gerceklesen check-in / check-out)
CREATE TABLE konaklama (
    id INT AUTO_INCREMENT PRIMARY KEY,
    rezervasyon_id INT NOT NULL UNIQUE,
    gercek_giris DATETIME NOT NULL,
    gercek_cikis DATETIME NULL,
    personel_id INT NOT NULL,
    CONSTRAINT fk_konaklama_rez FOREIGN KEY (rezervasyon_id) REFERENCES rezervasyon(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_konaklama_personel FOREIGN KEY (personel_id) REFERENCES personel(id)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 9. Ek Hizmet (kahvalti, spa, otopark vb.)
CREATE TABLE ek_hizmet (
    id INT AUTO_INCREMENT PRIMARY KEY,
    ad VARCHAR(80) NOT NULL UNIQUE,
    birim_fiyat DECIMAL(10, 2) NOT NULL,
    CONSTRAINT chk_ek_hizmet_fiyat CHECK (birim_fiyat >= 0)
) ENGINE=InnoDB;

-- 10. Konaklama Hizmeti
-- Not: birim_fiyat, hizmetin eklendigi andaki fiyatin kopyasidir.
--      ek_hizmet tablosundaki fiyat sonradan degisse bile gecmis faturalar korunur.
CREATE TABLE konaklama_hizmeti (
    id INT AUTO_INCREMENT PRIMARY KEY,
    konaklama_id INT NOT NULL,
    ek_hizmet_id INT NOT NULL,
    adet INT NOT NULL,
    birim_fiyat DECIMAL(10, 2) NOT NULL,
    tarih DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_kh_konaklama FOREIGN KEY (konaklama_id) REFERENCES konaklama(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_kh_hizmet FOREIGN KEY (ek_hizmet_id) REFERENCES ek_hizmet(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_kh_adet CHECK (adet > 0),
    CONSTRAINT chk_kh_fiyat CHECK (birim_fiyat >= 0)
) ENGINE=InnoDB;

-- 11. Odeme
CREATE TABLE odeme (
    id INT AUTO_INCREMENT PRIMARY KEY,
    konaklama_id INT NOT NULL,
    tutar DECIMAL(10, 2) NOT NULL,
    odeme_turu VARCHAR(10) NOT NULL,
    tarih DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_odeme_konaklama FOREIGN KEY (konaklama_id) REFERENCES konaklama(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_odeme_tutar CHECK (tutar > 0),
    CONSTRAINT chk_odeme_turu CHECK (odeme_turu IN ('nakit', 'kart'))
) ENGINE=InnoDB;

-- 12. Temizlik Kaydi
CREATE TABLE temizlik_kaydi (
    id INT AUTO_INCREMENT PRIMARY KEY,
    oda_id INT NOT NULL,
    personel_id INT NOT NULL,
    tarih DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    durum VARCHAR(20) NOT NULL,
    CONSTRAINT fk_temizlik_oda FOREIGN KEY (oda_id) REFERENCES oda(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_temizlik_personel FOREIGN KEY (personel_id) REFERENCES personel(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_temizlik_durum CHECK (durum IN ('planlandi', 'tamamlandi'))
) ENGINE=InnoDB;

-- 13. Islem Log (trigger'lar tarafindan doldurulur)
CREATE TABLE islem_log (
    id INT AUTO_INCREMENT PRIMARY KEY,
    tablo_adi VARCHAR(50) NOT NULL,
    islem_turu VARCHAR(10) NOT NULL,
    kayit_id INT,
    detay TEXT,
    islem_zamani DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_log_islem CHECK (islem_turu IN ('INSERT', 'UPDATE', 'DELETE'))
) ENGINE=InnoDB;


-- ############################################################################
-- KAYNAK: 02_triggers.sql
-- ############################################################################

-- ============================================================================
-- Otel Rezervasyon ve Konaklama Yonetim Sistemi
-- 02_triggers.sql - Tetikleyiciler (cakisma kontrolu, oda durumu, loglama)
-- ============================================================================

USE otel_db;

DELIMITER $$

-- ----------------------------------------------------------------------------
-- 1. Cakisan tarihli rezervasyonu engelleyen tetikleyiciler (INSERT / UPDATE)
-- ----------------------------------------------------------------------------
CREATE TRIGGER trg_rezervasyon_cakisma_ins
BEFORE INSERT ON rezervasyon
FOR EACH ROW
BEGIN
    IF NEW.cikis_tarihi <= NEW.giris_tarihi THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cikis tarihi giris tarihinden sonra olmalidir';
    END IF;

    IF NEW.durum <> 'iptal' AND EXISTS (
        SELECT 1
        FROM rezervasyon r
        WHERE r.oda_id = NEW.oda_id
          AND r.durum <> 'iptal'
          AND NEW.giris_tarihi < r.cikis_tarihi
          AND NEW.cikis_tarihi > r.giris_tarihi
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Bu oda secilen tarihlerde zaten rezerve edilmis';
    END IF;
END$$

CREATE TRIGGER trg_rezervasyon_cakisma_upd
BEFORE UPDATE ON rezervasyon
FOR EACH ROW
BEGIN
    IF NEW.cikis_tarihi <= NEW.giris_tarihi THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cikis tarihi giris tarihinden sonra olmalidir';
    END IF;

    IF NEW.durum <> 'iptal' AND EXISTS (
        SELECT 1
        FROM rezervasyon r
        WHERE r.oda_id = NEW.oda_id
          AND r.id <> NEW.id
          AND r.durum <> 'iptal'
          AND NEW.giris_tarihi < r.cikis_tarihi
          AND NEW.cikis_tarihi > r.giris_tarihi
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Bu oda secilen tarihlerde zaten rezerve edilmis';
    END IF;
END$$

-- ----------------------------------------------------------------------------
-- 2. Check-in ve check-out sirasinda oda (ve rezervasyon) durumunu guncelleyen
--    tetikleyiciler
-- ----------------------------------------------------------------------------
CREATE TRIGGER trg_konaklama_checkin
AFTER INSERT ON konaklama
FOR EACH ROW
BEGIN
    UPDATE oda o
    JOIN rezervasyon r ON r.oda_id = o.id
    SET o.durum = 'dolu'
    WHERE r.id = NEW.rezervasyon_id;
END$$

CREATE TRIGGER trg_konaklama_checkout
AFTER UPDATE ON konaklama
FOR EACH ROW
BEGIN
    IF OLD.gercek_cikis IS NULL AND NEW.gercek_cikis IS NOT NULL THEN
        UPDATE oda o
        JOIN rezervasyon r ON r.oda_id = o.id
        SET o.durum = 'temizlikte'
        WHERE r.id = NEW.rezervasyon_id;

        UPDATE rezervasyon
        SET durum = 'tamamlandi'
        WHERE id = NEW.rezervasyon_id;
    END IF;
END$$

-- ----------------------------------------------------------------------------
-- 3. Rezervasyon ve odeme tablolarindaki degisiklikleri islem_log tablosuna
--    yazan tetikleyiciler (6 adet)
-- ----------------------------------------------------------------------------
CREATE TRIGGER trg_log_rezervasyon_ins
AFTER INSERT ON rezervasyon
FOR EACH ROW
BEGIN
    INSERT INTO islem_log (tablo_adi, islem_turu, kayit_id, detay)
    VALUES (
        'rezervasyon',
        'INSERT',
        NEW.id,
        CONCAT('oda_id=', NEW.oda_id, ', misafir_id=', NEW.misafir_id,
               ', tarih=', NEW.giris_tarihi, '..', NEW.cikis_tarihi,
               ', durum=', NEW.durum)
    );
END$$

CREATE TRIGGER trg_log_rezervasyon_upd
AFTER UPDATE ON rezervasyon
FOR EACH ROW
BEGIN
    INSERT INTO islem_log (tablo_adi, islem_turu, kayit_id, detay)
    VALUES (
        'rezervasyon',
        'UPDATE',
        NEW.id,
        CONCAT('durum: ', OLD.durum, ' -> ', NEW.durum,
               ', tarih: ', OLD.giris_tarihi, '..', OLD.cikis_tarihi,
               ' -> ', NEW.giris_tarihi, '..', NEW.cikis_tarihi,
               ', oda_id: ', OLD.oda_id, ' -> ', NEW.oda_id)
    );
END$$

CREATE TRIGGER trg_log_rezervasyon_del
AFTER DELETE ON rezervasyon
FOR EACH ROW
BEGIN
    INSERT INTO islem_log (tablo_adi, islem_turu, kayit_id, detay)
    VALUES (
        'rezervasyon',
        'DELETE',
        OLD.id,
        CONCAT('silinen oda_id=', OLD.oda_id, ', misafir_id=', OLD.misafir_id,
               ', tarih=', OLD.giris_tarihi, '..', OLD.cikis_tarihi,
               ', durum=', OLD.durum)
    );
END$$

CREATE TRIGGER trg_log_odeme_ins
AFTER INSERT ON odeme
FOR EACH ROW
BEGIN
    INSERT INTO islem_log (tablo_adi, islem_turu, kayit_id, detay)
    VALUES (
        'odeme',
        'INSERT',
        NEW.id,
        CONCAT('konaklama_id=', NEW.konaklama_id,
               ', tutar=', NEW.tutar,
               ', tur=', NEW.odeme_turu)
    );
END$$

CREATE TRIGGER trg_log_odeme_upd
AFTER UPDATE ON odeme
FOR EACH ROW
BEGIN
    INSERT INTO islem_log (tablo_adi, islem_turu, kayit_id, detay)
    VALUES (
        'odeme',
        'UPDATE',
        NEW.id,
        CONCAT('tutar: ', OLD.tutar, ' -> ', NEW.tutar,
               ', tur: ', OLD.odeme_turu, ' -> ', NEW.odeme_turu)
    );
END$$

CREATE TRIGGER trg_log_odeme_del
AFTER DELETE ON odeme
FOR EACH ROW
BEGIN
    INSERT INTO islem_log (tablo_adi, islem_turu, kayit_id, detay)
    VALUES (
        'odeme',
        'DELETE',
        OLD.id,
        CONCAT('silinen konaklama_id=', OLD.konaklama_id,
               ', tutar=', OLD.tutar,
               ', tur=', OLD.odeme_turu)
    );
END$$

DELIMITER ;


-- ############################################################################
-- KAYNAK: 03_procedures.sql
-- ############################################################################

-- ============================================================================
-- Otel Rezervasyon ve Konaklama Yonetim Sistemi
-- 03_procedures.sql - Fonksiyon ve sakli prosedurler
-- ============================================================================

USE otel_db;

DELIMITER $$

-- ----------------------------------------------------------------------------
-- Yardimci Fonksiyon: Sezon fiyatlarina gore rezervasyon toplam tutarini hesaplar
-- (giris dahil, cikis haric her gece icin o geceye ait sezon fiyati toplanir;
--  sezon fiyati tanimli olmayan gecelerde oda_tipi.temel_fiyat kullanilir)
-- ----------------------------------------------------------------------------
CREATE FUNCTION fn_rezervasyon_tutari(
    p_oda_id INT,
    p_giris DATE,
    p_cikis DATE
)
RETURNS DECIMAL(10, 2)
READS SQL DATA
BEGIN
    DECLARE v_oda_tipi_id INT;
    DECLARE v_temel_fiyat DECIMAL(10, 2);
    DECLARE v_tarih DATE;
    DECLARE v_gecelik DECIMAL(10, 2);
    DECLARE v_toplam DECIMAL(10, 2) DEFAULT 0.00;

    SELECT o.oda_tipi_id, ot.temel_fiyat
      INTO v_oda_tipi_id, v_temel_fiyat
    FROM oda o
    JOIN oda_tipi ot ON ot.id = o.oda_tipi_id
    WHERE o.id = p_oda_id;

    IF v_oda_tipi_id IS NULL THEN
        RETURN 0.00;
    END IF;

    SET v_tarih = p_giris;
    WHILE v_tarih < p_cikis DO
        SET v_gecelik = NULL;

        SELECT sf.gecelik_fiyat
          INTO v_gecelik
        FROM sezon_fiyati sf
        WHERE sf.oda_tipi_id = v_oda_tipi_id
          AND v_tarih BETWEEN sf.baslangic_tarihi AND sf.bitis_tarihi
        ORDER BY sf.baslangic_tarihi DESC, sf.id DESC
        LIMIT 1;

        SET v_toplam = v_toplam + COALESCE(v_gecelik, v_temel_fiyat);
        SET v_tarih = DATE_ADD(v_tarih, INTERVAL 1 DAY);
    END WHILE;

    RETURN v_toplam;
END$$

-- ----------------------------------------------------------------------------
-- 1. Verilen tarih araligi ve oda tipi icin bos odalari listeleyen prosedur
--    p_oda_tipi_id NULL gonderilirse tum oda tipleri aranir.
-- ----------------------------------------------------------------------------
CREATE PROCEDURE sp_bos_odalar(
    IN p_giris DATE,
    IN p_cikis DATE,
    IN p_oda_tipi_id INT
)
BEGIN
    IF p_giris IS NULL OR p_cikis IS NULL OR p_cikis <= p_giris THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Gecerli bir tarih araligi giriniz (cikis > giris)';
    END IF;

    SELECT
        o.id AS oda_id,
        o.oda_no,
        o.kat,
        ot.id AS oda_tipi_id,
        ot.ad AS oda_tipi,
        ot.kapasite,
        DATEDIFF(p_cikis, p_giris) AS gece_sayisi,
        fn_rezervasyon_tutari(o.id, p_giris, p_cikis) AS toplam_fiyat
    FROM oda o
    JOIN oda_tipi ot ON ot.id = o.oda_tipi_id
    WHERE o.durum <> 'bakimda'
      AND (p_oda_tipi_id IS NULL OR o.oda_tipi_id = p_oda_tipi_id)
      AND NOT EXISTS (
          SELECT 1
          FROM rezervasyon r
          WHERE r.oda_id = o.id
            AND r.durum <> 'iptal'
            AND p_giris < r.cikis_tarihi
            AND p_cikis > r.giris_tarihi
      )
    ORDER BY ot.kapasite, o.kat, o.oda_no;
END$$

-- ----------------------------------------------------------------------------
-- 2. Bir konaklamanin toplam tutarini (sezon fiyatlari + ek hizmetler)
--    hesaplayan prosedur
-- ----------------------------------------------------------------------------
CREATE PROCEDURE sp_konaklama_tutari(
    IN p_konaklama_id INT
)
BEGIN
    DECLARE v_oda_id INT;
    DECLARE v_giris DATE;
    DECLARE v_cikis DATE;
    DECLARE v_oda_tutari DECIMAL(10, 2);
    DECLARE v_hizmet_tutari DECIMAL(10, 2);
    DECLARE v_odenen DECIMAL(10, 2);

    SELECT r.oda_id, r.giris_tarihi, r.cikis_tarihi
      INTO v_oda_id, v_giris, v_cikis
    FROM konaklama k
    JOIN rezervasyon r ON r.id = k.rezervasyon_id
    WHERE k.id = p_konaklama_id;

    IF v_oda_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Konaklama kaydi bulunamadi';
    END IF;

    SET v_oda_tutari = fn_rezervasyon_tutari(v_oda_id, v_giris, v_cikis);

    SELECT COALESCE(SUM(kh.adet * kh.birim_fiyat), 0.00)
      INTO v_hizmet_tutari
    FROM konaklama_hizmeti kh
    WHERE kh.konaklama_id = p_konaklama_id;

    SELECT COALESCE(SUM(od.tutar), 0.00)
      INTO v_odenen
    FROM odeme od
    WHERE od.konaklama_id = p_konaklama_id;

    SELECT
        p_konaklama_id AS konaklama_id,
        DATEDIFF(v_cikis, v_giris) AS gece_sayisi,
        v_oda_tutari AS oda_tutari,
        v_hizmet_tutari AS hizmet_tutari,
        (v_oda_tutari + v_hizmet_tutari) AS genel_toplam,
        v_odenen AS odenen,
        GREATEST(0.00, (v_oda_tutari + v_hizmet_tutari) - v_odenen) AS kalan;
END$$

-- ----------------------------------------------------------------------------
-- 3. Aylik doluluk orani ve gelir raporu ureten prosedur
--    Oda tipi bazinda satirlar + en altta GENEL TOPLAM satiri dondurur.
-- ----------------------------------------------------------------------------
CREATE PROCEDURE sp_aylik_rapor(
    IN p_yil INT,
    IN p_ay INT
)
BEGIN
    DECLARE v_ay_basi DATE;
    DECLARE v_ay_sonu_haric DATE;
    DECLARE v_gun_sayisi INT;

    IF p_ay IS NULL OR p_ay < 1 OR p_ay > 12 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Ay degeri 1 ile 12 arasinda olmalidir';
    END IF;

    SET v_ay_basi = STR_TO_DATE(CONCAT(p_yil, '-', LPAD(p_ay, 2, '0'), '-01'), '%Y-%m-%d');
    SET v_ay_sonu_haric = DATE_ADD(v_ay_basi, INTERVAL 1 MONTH);
    SET v_gun_sayisi = DAY(LAST_DAY(v_ay_basi));

    SELECT
        oda_tipi,
        toplam_oda,
        satilan_gece,
        kapasite_gece,
        ROUND(IF(kapasite_gece > 0, satilan_gece * 100.0 / kapasite_gece, 0), 2) AS doluluk_orani,
        gelir
    FROM (
        SELECT
            ot.id AS sira_id,
            ot.ad AS oda_tipi,
            COALESCE(od_say.toplam_oda, 0) AS toplam_oda,
            COALESCE(rez_gece.satilan_gece, 0) AS satilan_gece,
            COALESCE(od_say.toplam_oda, 0) * v_gun_sayisi AS kapasite_gece,
            COALESCE(odm_gelir.gelir, 0.00) AS gelir
        FROM oda_tipi ot
        LEFT JOIN (
            SELECT oda_tipi_id, COUNT(*) AS toplam_oda
            FROM oda
            GROUP BY oda_tipi_id
        ) od_say ON od_say.oda_tipi_id = ot.id
        LEFT JOIN (
            SELECT
                o.oda_tipi_id,
                SUM(GREATEST(0, DATEDIFF(
                    LEAST(r.cikis_tarihi, v_ay_sonu_haric),
                    GREATEST(r.giris_tarihi, v_ay_basi)
                ))) AS satilan_gece
            FROM rezervasyon r
            JOIN oda o ON o.id = r.oda_id
            WHERE r.durum <> 'iptal'
              AND r.giris_tarihi < v_ay_sonu_haric
              AND r.cikis_tarihi > v_ay_basi
            GROUP BY o.oda_tipi_id
        ) rez_gece ON rez_gece.oda_tipi_id = ot.id
        LEFT JOIN (
            SELECT
                o.oda_tipi_id,
                SUM(odm.tutar) AS gelir
            FROM odeme odm
            JOIN konaklama k ON k.id = odm.konaklama_id
            JOIN rezervasyon r ON r.id = k.rezervasyon_id
            JOIN oda o ON o.id = r.oda_id
            WHERE odm.tarih >= v_ay_basi
              AND odm.tarih < v_ay_sonu_haric
            GROUP BY o.oda_tipi_id
        ) odm_gelir ON odm_gelir.oda_tipi_id = ot.id

        UNION ALL

        SELECT
            999999 AS sira_id,
            'GENEL TOPLAM' AS oda_tipi,
            (SELECT COUNT(*) FROM oda) AS toplam_oda,
            COALESCE((
                SELECT SUM(GREATEST(0, DATEDIFF(
                    LEAST(r.cikis_tarihi, v_ay_sonu_haric),
                    GREATEST(r.giris_tarihi, v_ay_basi)
                )))
                FROM rezervasyon r
                WHERE r.durum <> 'iptal'
                  AND r.giris_tarihi < v_ay_sonu_haric
                  AND r.cikis_tarihi > v_ay_basi
            ), 0) AS satilan_gece,
            (SELECT COUNT(*) FROM oda) * v_gun_sayisi AS kapasite_gece,
            COALESCE((
                SELECT SUM(odm.tutar)
                FROM odeme odm
                WHERE odm.tarih >= v_ay_basi
                  AND odm.tarih < v_ay_sonu_haric
            ), 0.00) AS gelir
    ) rapor
    ORDER BY sira_id;
END$$

-- ----------------------------------------------------------------------------
-- 4. Check-in proseduru
-- ----------------------------------------------------------------------------
CREATE PROCEDURE sp_check_in(
    IN p_rezervasyon_id INT,
    IN p_personel_id INT
)
BEGIN
    DECLARE v_durum VARCHAR(20);
    DECLARE v_giris DATE;
    DECLARE v_konaklama_var INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    SELECT durum, giris_tarihi
      INTO v_durum, v_giris
    FROM rezervasyon
    WHERE id = p_rezervasyon_id
    FOR UPDATE;

    IF v_durum IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Rezervasyon bulunamadi';
    END IF;

    IF v_durum NOT IN ('beklemede', 'onayli') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Bu durumdaki rezervasyon icin check-in yapilamaz';
    END IF;

    IF v_giris > CURDATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Giris tarihi gelmeden check-in yapilamaz';
    END IF;

    SELECT COUNT(*)
      INTO v_konaklama_var
    FROM konaklama
    WHERE rezervasyon_id = p_rezervasyon_id;

    IF v_konaklama_var > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Bu rezervasyon icin zaten check-in yapilmis';
    END IF;

    INSERT INTO konaklama (rezervasyon_id, gercek_giris, gercek_cikis, personel_id)
    VALUES (p_rezervasyon_id, NOW(), NULL, p_personel_id);

    UPDATE rezervasyon
    SET durum = 'onayli'
    WHERE id = p_rezervasyon_id;

    COMMIT;
END$$

-- ----------------------------------------------------------------------------
-- 5. Transaction icinde check-out proseduru
--    Konaklama kapatilir, odeme kaydedilir, oda durumu guncellenir;
--    herhangi bir adim basarisiz olursa tum degisiklikler ROLLBACK edilir.
-- ----------------------------------------------------------------------------
CREATE PROCEDURE sp_check_out(
    IN p_konaklama_id INT,
    IN p_odeme_turu VARCHAR(10),
    IN p_tutar DECIMAL(10, 2)
)
BEGIN
    DECLARE v_oda_id INT;
    DECLARE v_giris DATE;
    DECLARE v_cikis DATE;
    DECLARE v_gercek_cikis DATETIME;
    DECLARE v_oda_tutari DECIMAL(10, 2);
    DECLARE v_hizmet_tutari DECIMAL(10, 2);
    DECLARE v_onceki_odeme DECIMAL(10, 2);
    DECLARE v_kalan DECIMAL(10, 2);
    DECLARE v_hata_mesaji VARCHAR(128);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    SELECT k.gercek_cikis, r.oda_id, r.giris_tarihi, r.cikis_tarihi
      INTO v_gercek_cikis, v_oda_id, v_giris, v_cikis
    FROM konaklama k
    JOIN rezervasyon r ON r.id = k.rezervasyon_id
    WHERE k.id = p_konaklama_id
    FOR UPDATE;

    IF v_oda_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Konaklama kaydi bulunamadi';
    END IF;

    IF v_gercek_cikis IS NOT NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Bu konaklama zaten kapatilmis';
    END IF;

    SET v_oda_tutari = fn_rezervasyon_tutari(v_oda_id, v_giris, v_cikis);

    SELECT COALESCE(SUM(kh.adet * kh.birim_fiyat), 0.00)
      INTO v_hizmet_tutari
    FROM konaklama_hizmeti kh
    WHERE kh.konaklama_id = p_konaklama_id;

    SELECT COALESCE(SUM(od.tutar), 0.00)
      INTO v_onceki_odeme
    FROM odeme od
    WHERE od.konaklama_id = p_konaklama_id;

    SET v_kalan = GREATEST(0.00, (v_oda_tutari + v_hizmet_tutari) - v_onceki_odeme);

    -- 1. Konaklamayi kapat (trigger oda durumunu 'temizlikte', rezervasyonu 'tamamlandi' yapar)
    UPDATE konaklama
    SET gercek_cikis = NOW()
    WHERE id = p_konaklama_id;

    -- 2. Odemeyi kaydet (tutar <= 0 veya gecersiz odeme_turu ise CHECK hatasi -> ROLLBACK)
    INSERT INTO odeme (konaklama_id, tutar, odeme_turu, tarih)
    VALUES (p_konaklama_id, p_tutar, p_odeme_turu, NOW());

    -- 3. Eksik odeme kontrolu (basarisizsa konaklama guncellemesi ve odeme ROLLBACK edilir)
    IF p_tutar < v_kalan THEN
        SET v_hata_mesaji = CONCAT('Odeme tutari eksik: kalan ', ROUND(v_kalan, 2));
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = v_hata_mesaji;
    END IF;

    -- 4. Oda durumunu acikca temizlikte yap
    UPDATE oda
    SET durum = 'temizlikte'
    WHERE id = v_oda_id;

    COMMIT;
END$$

DELIMITER ;


-- ############################################################################
-- KAYNAK: 04_views.sql
-- ############################################################################

-- ============================================================================
-- Otel Rezervasyon ve Konaklama Yonetim Sistemi
-- 04_views.sql - Gorunumler (VIEW)
-- ============================================================================

USE otel_db;

-- 1. Bugun giris ve cikis yapacak misafirler listesi
CREATE OR REPLACE VIEW vw_bugun_giris_cikis AS
SELECT
    'GIRIS' AS hareket_turu,
    r.id AS rezervasyon_id,
    NULL AS konaklama_id,
    CONCAT(m.ad, ' ', m.soyad) AS misafir_ad_soyad,
    m.telefon,
    o.oda_no,
    r.giris_tarihi,
    r.cikis_tarihi,
    r.kisi_sayisi
FROM rezervasyon r
JOIN misafir m ON m.id = r.misafir_id
JOIN oda o ON o.id = r.oda_id
LEFT JOIN konaklama k ON k.rezervasyon_id = r.id
WHERE r.giris_tarihi = CURDATE()
  AND r.durum IN ('beklemede', 'onayli')
  AND k.id IS NULL

UNION ALL

SELECT
    'CIKIS' AS hareket_turu,
    r.id AS rezervasyon_id,
    k.id AS konaklama_id,
    CONCAT(m.ad, ' ', m.soyad) AS misafir_ad_soyad,
    m.telefon,
    o.oda_no,
    r.giris_tarihi,
    r.cikis_tarihi,
    r.kisi_sayisi
FROM konaklama k
JOIN rezervasyon r ON r.id = k.rezervasyon_id
JOIN misafir m ON m.id = r.misafir_id
JOIN oda o ON o.id = r.oda_id
WHERE r.cikis_tarihi = CURDATE()
  AND k.gercek_cikis IS NULL;

-- 2. Oda bazinda guncel durum, son temizlik tarihi ve aktif misafir
CREATE OR REPLACE VIEW vw_oda_durumu AS
SELECT
    o.id AS oda_id,
    o.oda_no,
    o.kat,
    ot.ad AS oda_tipi,
    o.durum,
    tk.son_temizlik_tarihi,
    ak.aktif_misafir
FROM oda o
JOIN oda_tipi ot ON ot.id = o.oda_tipi_id
LEFT JOIN (
    SELECT oda_id, MAX(tarih) AS son_temizlik_tarihi
    FROM temizlik_kaydi
    WHERE durum = 'tamamlandi'
    GROUP BY oda_id
) tk ON tk.oda_id = o.id
LEFT JOIN (
    SELECT
        r.oda_id,
        CONCAT(m.ad, ' ', m.soyad) AS aktif_misafir
    FROM konaklama k
    JOIN rezervasyon r ON r.id = k.rezervasyon_id
    JOIN misafir m ON m.id = r.misafir_id
    WHERE k.gercek_cikis IS NULL
) ak ON ak.oda_id = o.id
ORDER BY o.kat, o.oda_no;


-- ############################################################################
-- KAYNAK: 05_indexes.sql
-- ############################################################################

-- ============================================================================
-- Otel Rezervasyon ve Konaklama Yonetim Sistemi
-- 05_indexes.sql - Sik sorgulanan sutunlar icin indeksler
-- ============================================================================

USE otel_db;

-- Rezervasyon tarih araligi ve oda cakisma sorgulari icin bilesik indeks
CREATE INDEX idx_rez_oda_tarih ON rezervasyon (oda_id, giris_tarihi, cikis_tarihi);

-- Gunluk giris / cikis listeleri ve aylik rapor sorgulari icin indeksler
CREATE INDEX idx_rez_giris ON rezervasyon (giris_tarihi);
CREATE INDEX idx_rez_cikis ON rezervasyon (cikis_tarihi);

-- Misafirin kendi rezervasyonlarini durumuna gore sorgulamasi icin bilesik indeks
CREATE INDEX idx_rez_misafir_durum ON rezervasyon (misafir_id, durum);

-- Aylik gelir raporu icin odeme tarihi indeksi
CREATE INDEX idx_odeme_tarih ON odeme (tarih);

-- Sezon fiyati aramalari icin bilesik indeks
CREATE INDEX idx_sezon_tip_tarih ON sezon_fiyati (oda_tipi_id, baslangic_tarihi, bitis_tarihi);

-- Not: oda.oda_no ve misafir.eposta sutunlari UNIQUE kisitina sahip oldugu icin
--      MySQL tarafindan otomatik olarak B-Tree indeks olusturulmustur.


-- ############################################################################
-- KAYNAK: 06_seed_data.sql
-- ############################################################################

-- ============================================================================
-- Otel Rezervasyon ve Konaklama Yonetim Sistemi
-- 06_seed_data.sql - Ornek veriler (24 oda, 50 misafir, 200+ rezervasyon)
-- Not: Kullanici hesaplari BCrypt hash gerektirdigi icin backend tarafindaki
--      DataInitializer sinifi tarafindan olusturulur.
-- ============================================================================

USE otel_db;

-- 1. Oda Tipleri (3 tip)
INSERT INTO oda_tipi (ad, kapasite, aciklama, temel_fiyat) VALUES
('standart', 2, 'Cift kisilik veya iki tek kisilik yatak, klima, Wi-Fi, TV', 1500.00),
('deluxe', 3, 'Genis sehir manzarali oda, oturma alani, minibar, balkon', 2500.00),
('suit', 4, 'Ayri oturma odali luks suit, jakuzi, panoramik manzara', 4000.00);

-- 2. Odalar (3 kat x 8 oda = 24 oda)
INSERT INTO oda (oda_no, kat, oda_tipi_id, durum) VALUES
-- 1. Kat
('101', 1, 1, 'bos'), ('102', 1, 1, 'bos'), ('103', 1, 1, 'bos'), ('104', 1, 1, 'bos'),
('105', 1, 1, 'bos'), ('106', 1, 1, 'bos'), ('107', 1, 2, 'bos'), ('108', 1, 2, 'bos'),
-- 2. Kat
('201', 2, 1, 'bos'), ('202', 2, 1, 'bos'), ('203', 2, 2, 'bos'), ('204', 2, 2, 'bos'),
('205', 2, 2, 'bos'), ('206', 2, 2, 'bos'), ('207', 2, 3, 'bos'), ('208', 2, 3, 'bos'),
-- 3. Kat
('301', 3, 2, 'bos'), ('302', 3, 2, 'bos'), ('303', 3, 2, 'bos'), ('304', 3, 3, 'bos'),
('305', 3, 3, 'bos'), ('306', 3, 3, 'bos'), ('307', 3, 3, 'bos'), ('308', 3, 1, 'bakimda');

-- 3. Sezon Fiyatlari (onceki, mevcut ve gelecek yil)
SET @yil = YEAR(CURDATE());

INSERT INTO sezon_fiyati (oda_tipi_id, baslangic_tarihi, bitis_tarihi, gecelik_fiyat) VALUES
-- Mevcut yil - ilkbahar
(1, MAKEDATE(@yil, 1) + INTERVAL 2 MONTH,  MAKEDATE(@yil, 1) + INTERVAL 5 MONTH - INTERVAL 1 DAY, 1650.00),
(2, MAKEDATE(@yil, 1) + INTERVAL 2 MONTH,  MAKEDATE(@yil, 1) + INTERVAL 5 MONTH - INTERVAL 1 DAY, 2750.00),
(3, MAKEDATE(@yil, 1) + INTERVAL 2 MONTH,  MAKEDATE(@yil, 1) + INTERVAL 5 MONTH - INTERVAL 1 DAY, 4400.00),
-- Mevcut yil - yaz yuksek sezon (Haziran - Agustos)
(1, MAKEDATE(@yil, 1) + INTERVAL 5 MONTH,  MAKEDATE(@yil, 1) + INTERVAL 8 MONTH - INTERVAL 1 DAY, 2200.00),
(2, MAKEDATE(@yil, 1) + INTERVAL 5 MONTH,  MAKEDATE(@yil, 1) + INTERVAL 8 MONTH - INTERVAL 1 DAY, 3600.00),
(3, MAKEDATE(@yil, 1) + INTERVAL 5 MONTH,  MAKEDATE(@yil, 1) + INTERVAL 8 MONTH - INTERVAL 1 DAY, 5800.00),
-- Mevcut yil - sonbahar (Eylul - Kasim)
(1, MAKEDATE(@yil, 1) + INTERVAL 8 MONTH,  MAKEDATE(@yil, 1) + INTERVAL 11 MONTH - INTERVAL 1 DAY, 1800.00),
(2, MAKEDATE(@yil, 1) + INTERVAL 8 MONTH,  MAKEDATE(@yil, 1) + INTERVAL 11 MONTH - INTERVAL 1 DAY, 2950.00),
(3, MAKEDATE(@yil, 1) + INTERVAL 8 MONTH,  MAKEDATE(@yil, 1) + INTERVAL 11 MONTH - INTERVAL 1 DAY, 4700.00),
-- Mevcut yil - yilbasi yuksek sezon (20 Aralik - 31 Aralik)
(1, STR_TO_DATE(CONCAT(@yil, '-12-20'), '%Y-%m-%d'), STR_TO_DATE(CONCAT(@yil, '-12-31'), '%Y-%m-%d'), 2400.00),
(2, STR_TO_DATE(CONCAT(@yil, '-12-20'), '%Y-%m-%d'), STR_TO_DATE(CONCAT(@yil, '-12-31'), '%Y-%m-%d'), 3900.00),
(3, STR_TO_DATE(CONCAT(@yil, '-12-20'), '%Y-%m-%d'), STR_TO_DATE(CONCAT(@yil, '-12-31'), '%Y-%m-%d'), 6200.00),
-- Gelecek yil - kis / bahar
(1, STR_TO_DATE(CONCAT(@yil + 1, '-01-01'), '%Y-%m-%d'), STR_TO_DATE(CONCAT(@yil + 1, '-01-05'), '%Y-%m-%d'), 2400.00),
(2, STR_TO_DATE(CONCAT(@yil + 1, '-01-01'), '%Y-%m-%d'), STR_TO_DATE(CONCAT(@yil + 1, '-01-05'), '%Y-%m-%d'), 3900.00),
(3, STR_TO_DATE(CONCAT(@yil + 1, '-01-01'), '%Y-%m-%d'), STR_TO_DATE(CONCAT(@yil + 1, '-01-05'), '%Y-%m-%d'), 6200.00),
(1, STR_TO_DATE(CONCAT(@yil + 1, '-06-01'), '%Y-%m-%d'), STR_TO_DATE(CONCAT(@yil + 1, '-08-31'), '%Y-%m-%d'), 2450.00),
(2, STR_TO_DATE(CONCAT(@yil + 1, '-06-01'), '%Y-%m-%d'), STR_TO_DATE(CONCAT(@yil + 1, '-08-31'), '%Y-%m-%d'), 3950.00),
(3, STR_TO_DATE(CONCAT(@yil + 1, '-06-01'), '%Y-%m-%d'), STR_TO_DATE(CONCAT(@yil + 1, '-08-31'), '%Y-%m-%d'), 6400.00);

-- 4. Ek Hizmetler (6 adet)
INSERT INTO ek_hizmet (ad, birim_fiyat) VALUES
('Acik Bufe Kahvalti', 350.00),
('Spa ve Sauna Girisi', 900.00),
('Kapali Otopark (Gunluk)', 200.00),
('Oda Servisi', 450.00),
('Minibar Paketi', 300.00),
('Camasirhane Hizmeti', 250.00);

-- 5. Personel (8 kisi)
INSERT INTO personel (ad, soyad, gorev, ise_giris_tarihi) VALUES
('Didem', 'Avşar', 'yonetici', '2021-03-15'),
('Ceren', 'Demir', 'resepsiyon', '2022-06-01'),
('Mehmet', 'Kaya', 'resepsiyon', '2023-01-10'),
('Zeynep', 'Celik', 'resepsiyon', '2023-09-20'),
('Fatma', 'Sahin', 'kat_gorevlisi', '2021-11-05'),
('Ali', 'Yilmaz', 'kat_gorevlisi', '2022-04-12'),
('Ayse', 'Aydin', 'kat_gorevlisi', '2023-02-28'),
('Mustafa', 'Arslan', 'kat_gorevlisi', '2024-01-08');

-- 6. Misafirler (50 kisi)
INSERT INTO misafir (ad, soyad, kimlik_no, telefon, eposta, dogum_tarihi) VALUES
('Kerem', 'Aksoy', '10000000001', '05321000001', 'kerem.aksoy@ornek.com', '1990-05-12'),
('Defne', 'Yildiz', '10000000002', '05321000002', 'defne.yildiz@ornek.com', '1992-08-23'),
('Burak', 'Koc', '10000000003', '05321000003', 'burak.koc@ornek.com', '1988-02-14'),
('Selin', 'Ozdemir', '10000000004', '05321000004', 'selin.ozdemir@ornek.com', '1995-11-03'),
('Emre', 'Erdogan', '10000000005', '05321000005', 'emre.erdogan@ornek.com', '1985-07-19'),
('Ece', 'Kilic', '10000000006', '05321000006', 'ece.kilic@ornek.com', '1993-03-27'),
('Can', 'Aslan', '10000000007', '05321000007', 'can.aslan@ornek.com', '1991-09-09'),
('Derya', 'Cetin', '10000000008', '05321000008', 'derya.cetin@ornek.com', '1987-12-15'),
('Onur', 'Kara', '10000000009', '05321000009', 'onur.kara@ornek.com', '1994-04-02'),
('Melis', 'Korkmaz', '10000000010', '05321000010', 'melis.korkmaz@ornek.com', '1996-06-21'),
('Mert', 'Ozer', '10000000011', '05321000011', 'mert.ozer@ornek.com', '1989-10-11'),
('Irem', 'Sari', '10000000012', '05321000012', 'irem.sari@ornek.com', '1997-01-30'),
('Oguz', 'Bulut', '10000000013', '05321000013', 'oguz.bulut@ornek.com', '1984-08-05'),
('Gamze', 'Keskin', '10000000014', '05321000014', 'gamze.keskin@ornek.com', '1991-02-17'),
('Kaan', 'Avci', '10000000015', '05321000015', 'kaan.avci@ornek.com', '1990-11-28'),
('Deniz', 'Turan', '10000000016', '05321000016', 'deniz.turan@ornek.com', '1993-07-04'),
('Cem', 'Polat', '10000000017', '05321000017', 'cem.polat@ornek.com', '1986-03-13'),
('Seda', 'Kurt', '10000000018', '05321000018', 'seda.kurt@ornek.com', '1992-05-25'),
('Tolga', 'Ozcan', '10000000019', '05321000019', 'tolga.ozcan@ornek.com', '1988-09-16'),
('Basak', 'Gunes', '10000000020', '05321000020', 'basak.gunes@ornek.com', '1995-04-08'),
('Arda', 'Yalcin', '10000000021', '05321000021', 'arda.yalcin@ornek.com', '1998-01-22'),
('Nazli', 'Acar', '10000000022', '05321000022', 'nazli.acar@ornek.com', '1991-12-06'),
('Serkan', 'Taskin', '10000000023', '05321000023', 'serkan.taskin@ornek.com', '1983-06-14'),
('Pinar', 'Dogan', '10000000024', '05321000024', 'pinar.dogan@ornek.com', '1989-02-27'),
('Volkan', 'Ucar', '10000000025', '05321000025', 'volkan.ucar@ornek.com', '1987-10-19'),
('Cansu', 'Akin', '10000000026', '05321000026', 'cansu.akin@ornek.com', '1994-08-11'),
('Hakan', 'Yavuz', '10000000027', '05321000027', 'hakan.yavuz@ornek.com', '1982-05-03'),
('Tugba', 'Tekin', '10000000028', '05321000028', 'tugba.tekin@ornek.com', '1990-07-29'),
('Sinan', 'Cakir', '10000000029', '05321000029', 'sinan.cakir@ornek.com', '1986-11-12'),
('Gizem', 'Erdem', '10000000030', '05321000030', 'gizem.erdem@ornek.com', '1996-03-04'),
('Umut', 'Sen', '10000000031', '05321000031', 'umut.sen@ornek.com', '1993-09-25'),
('Leyla', 'Bozkurt', '10000000032', '05321000032', 'leyla.bozkurt@ornek.com', '1985-01-17'),
('Murat', 'Yildirim', '10000000033', '05321000033', 'murat.yildirim@ornek.com', '1981-04-23'),
('Asli', 'Guler', '10000000034', '05321000034', 'asli.guler@ornek.com', '1992-10-08'),
('Berk', 'Tuncer', '10000000035', '05321000035', 'berk.tuncer@ornek.com', '1997-06-15'),
('Simge', 'Demirtas', '10000000036', '05321000036', 'simge.demirtas@ornek.com', '1994-12-01'),
('Yusuf', 'Altun', '10000000037', '05321000037', 'yusuf.altun@ornek.com', '1989-08-18'),
('Merve', 'Isik', '10000000038', '05321000038', 'merve.isik@ornek.com', '1995-02-09'),
('Furkan', 'Kaplan', '10000000039', '05321000039', 'furkan.kaplan@ornek.com', '1991-05-26'),
('Buse', 'Sahin', '10000000040', '05321000040', 'buse.sahin@ornek.com', '1998-09-14'),
('Erkan', 'Akgun', '10000000041', '05321000041', 'erkan.akgun@ornek.com', '1980-07-02'),
('Nihan', 'Caliskan', '10000000042', '05321000042', 'nihan.caliskan@ornek.com', '1993-11-19'),
('Alper', 'Karaca', '10000000043', '05321000043', 'alper.karaca@ornek.com', '1987-03-31'),
('Sinem', 'Orhan', '10000000044', '05321000044', 'sinem.orhan@ornek.com', '1996-08-22'),
('Tarik', 'Durmaz', '10000000045', '05321000045', 'tarik.durmaz@ornek.com', '1984-12-10'),
('Zehra', 'Peker', '10000000046', '05321000046', 'zehra.peker@ornek.com', '1990-04-16'),
('Ilker', 'Balci', '10000000047', '05321000047', 'ilker.balci@ornek.com', '1988-06-28'),
('Hande', 'Ozgur', '10000000048', '05321000048', 'hande.ozgur@ornek.com', '1994-10-05'),
('Baris', 'Mutlu', '10000000049', '05321000049', 'baris.mutlu@ornek.com', '1992-01-11'),
('Sibel', 'Kaya', '10000000050', '05321000050', 'sibel.kaya@ornek.com', '1986-07-07');

-- 7. Rezervasyon, Konaklama, Ek Hizmet ve Odemeleri ureten gecici prosedur
DELIMITER $$

CREATE PROCEDURE sp_seed_rezervasyon()
BEGIN
    DECLARE v_oda_id INT;
    DECLARE v_oda_tipi_id INT;
    DECLARE v_kapasite INT;
    DECLARE v_oda_index INT DEFAULT 0;
    DECLARE v_giris DATE;
    DECLARE v_cikis DATE;
    DECLARE v_bitis_sinir DATE;
    DECLARE v_gece INT;
    DECLARE v_bosluk INT;
    DECLARE v_misafir_id INT;
    DECLARE v_kisi INT;
    DECLARE v_personel_id INT;
    DECLARE v_rez_id INT;
    DECLARE v_kon_id INT;
    DECLARE v_oda_tutari DECIMAL(10, 2);
    DECLARE v_hizmet_tutari DECIMAL(10, 2);
    DECLARE v_hizmet_id INT;
    DECLARE v_hizmet_fiyat DECIMAL(10, 2);
    DECLARE v_hizmet_sayisi INT;
    DECLARE v_hi INT;
    DECLARE v_adet INT;
    DECLARE v_durum VARCHAR(20);
    DECLARE v_sayac INT DEFAULT 0;
    DECLARE v_done INT DEFAULT 0;

    DECLARE cur_oda CURSOR FOR
        SELECT o.id, o.oda_tipi_id, ot.kapasite
        FROM oda o
        JOIN oda_tipi ot ON ot.id = o.oda_tipi_id
        WHERE o.durum <> 'bakimda'
        ORDER BY o.id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_bitis_sinir = DATE_ADD(CURDATE(), INTERVAL 60 DAY);

    OPEN cur_oda;

    oda_loop: LOOP
        FETCH cur_oda INTO v_oda_id, v_oda_tipi_id, v_kapasite;
        IF v_done = 1 THEN
            LEAVE oda_loop;
        END IF;

        SET v_oda_index = v_oda_index + 1;
        SET v_giris = DATE_SUB(CURDATE(), INTERVAL (180 - (v_oda_index MOD 5)) DAY);

        tarih_loop: WHILE v_giris < v_bitis_sinir DO
            SET v_sayac = v_sayac + 1;
            SET v_gece = 1 + ((v_sayac * 3 + v_oda_index) MOD 4); -- 1..4 gece
            SET v_cikis = DATE_ADD(v_giris, INTERVAL v_gece DAY);

            -- Oda 1-4: demo gunu garantili giris/cikis kayitlari icin son 3 gun ve sonrasi bos birakilir
            IF v_oda_index IN (1, 2, 3, 4) AND v_cikis > DATE_SUB(CURDATE(), INTERVAL 3 DAY) THEN
                LEAVE tarih_loop;
            END IF;

            SET v_misafir_id = 1 + ((v_sayac * 7 + v_oda_index * 3) MOD 50);
            SET v_kisi = 1 + (v_sayac MOD v_kapasite);
            SET v_personel_id = 2 + (v_sayac MOD 3); -- resepsiyon personeli (id 2,3,4)

            IF v_cikis < CURDATE() THEN
                -- Gecmis rezervasyonlarin yaklasik %10'u iptal, geri kalani tamamlandi
                IF (v_sayac MOD 10) = 0 THEN
                    INSERT INTO rezervasyon (misafir_id, oda_id, giris_tarihi, cikis_tarihi, kisi_sayisi, durum, olusturma_tarihi)
                    VALUES (v_misafir_id, v_oda_id, v_giris, v_cikis, v_kisi, 'iptal', DATE_SUB(v_giris, INTERVAL 10 DAY));
                ELSE
                    INSERT INTO rezervasyon (misafir_id, oda_id, giris_tarihi, cikis_tarihi, kisi_sayisi, durum, olusturma_tarihi)
                    VALUES (v_misafir_id, v_oda_id, v_giris, v_cikis, v_kisi, 'tamamlandi', DATE_SUB(v_giris, INTERVAL 7 DAY));
                    SET v_rez_id = LAST_INSERT_ID();

                    INSERT INTO konaklama (rezervasyon_id, gercek_giris, gercek_cikis, personel_id)
                    VALUES (
                        v_rez_id,
                        TIMESTAMP(v_giris, '14:00:00'),
                        TIMESTAMP(v_cikis, '11:00:00'),
                        v_personel_id
                    );
                    SET v_kon_id = LAST_INSERT_ID();

                    -- 1..2 adet ek hizmet
                    SET v_hizmet_tutari = 0.00;
                    SET v_hizmet_sayisi = (v_sayac MOD 3); -- 0, 1 veya 2
                    SET v_hi = 0;
                    WHILE v_hi < v_hizmet_sayisi DO
                        SET v_hizmet_id = 1 + ((v_sayac + v_hi * 2) MOD 6);
                        SET v_adet = 1 + (v_hi MOD 2);
                        SELECT birim_fiyat INTO v_hizmet_fiyat FROM ek_hizmet WHERE id = v_hizmet_id;

                        INSERT INTO konaklama_hizmeti (konaklama_id, ek_hizmet_id, adet, birim_fiyat, tarih)
                        VALUES (v_kon_id, v_hizmet_id, v_adet, v_hizmet_fiyat, TIMESTAMP(v_giris, '18:00:00'));

                        SET v_hizmet_tutari = v_hizmet_tutari + (v_adet * v_hizmet_fiyat);
                        SET v_hi = v_hi + 1;
                    END WHILE;

                    -- Tam tutarli odeme kaydi
                    SET v_oda_tutari = fn_rezervasyon_tutari(v_oda_id, v_giris, v_cikis);
                    INSERT INTO odeme (konaklama_id, tutar, odeme_turu, tarih)
                    VALUES (
                        v_kon_id,
                        v_oda_tutari + v_hizmet_tutari,
                        IF((v_sayac MOD 2) = 0, 'kart', 'nakit'),
                        TIMESTAMP(v_cikis, '11:05:00')
                    );
                END IF;
            ELSEIF v_giris < CURDATE() AND v_cikis > CURDATE() THEN
                -- Bugunu kapsayan aktif (acik) konaklama
                INSERT INTO rezervasyon (misafir_id, oda_id, giris_tarihi, cikis_tarihi, kisi_sayisi, durum, olusturma_tarihi)
                VALUES (v_misafir_id, v_oda_id, v_giris, v_cikis, v_kisi, 'onayli', DATE_SUB(v_giris, INTERVAL 5 DAY));
                SET v_rez_id = LAST_INSERT_ID();

                INSERT INTO konaklama (rezervasyon_id, gercek_giris, gercek_cikis, personel_id)
                VALUES (v_rez_id, TIMESTAMP(v_giris, '14:30:00'), NULL, v_personel_id);
                SET v_kon_id = LAST_INSERT_ID();

                SELECT birim_fiyat INTO v_hizmet_fiyat FROM ek_hizmet WHERE id = 1;
                INSERT INTO konaklama_hizmeti (konaklama_id, ek_hizmet_id, adet, birim_fiyat, tarih)
                VALUES (v_kon_id, 1, v_kisi, v_hizmet_fiyat, NOW());
            ELSEIF v_giris > CURDATE() THEN
                -- Gelecek rezervasyon
                SET v_durum = IF((v_sayac MOD 3) = 0, 'beklemede', 'onayli');
                INSERT INTO rezervasyon (misafir_id, oda_id, giris_tarihi, cikis_tarihi, kisi_sayisi, durum, olusturma_tarihi)
                VALUES (v_misafir_id, v_oda_id, v_giris, v_cikis, v_kisi, v_durum, NOW());
            END IF;

            SET v_bosluk = 5 + ((v_sayac * 5 + v_oda_index) MOD 7); -- 5..11 gun bosluk
            SET v_giris = DATE_ADD(v_cikis, INTERVAL v_bosluk DAY);
        END WHILE tarih_loop;
    END LOOP oda_loop;

    CLOSE cur_oda;

    -- Demo gunu icin garantili 2 GIRIS (oda 101 ve 102)
    INSERT INTO rezervasyon (misafir_id, oda_id, giris_tarihi, cikis_tarihi, kisi_sayisi, durum, olusturma_tarihi)
    VALUES
    (1, 1, CURDATE(), DATE_ADD(CURDATE(), INTERVAL 2 DAY), 2, 'onayli', DATE_SUB(NOW(), INTERVAL 3 DAY)),
    (2, 2, CURDATE(), DATE_ADD(CURDATE(), INTERVAL 3 DAY), 1, 'beklemede', DATE_SUB(NOW(), INTERVAL 2 DAY));

    -- Demo gunu icin garantili 2 CIKIS (acik konaklama: oda 103 ve 104)
    INSERT INTO rezervasyon (misafir_id, oda_id, giris_tarihi, cikis_tarihi, kisi_sayisi, durum, olusturma_tarihi)
    VALUES (3, 3, DATE_SUB(CURDATE(), INTERVAL 2 DAY), CURDATE(), 2, 'onayli', DATE_SUB(NOW(), INTERVAL 8 DAY));
    SET v_rez_id = LAST_INSERT_ID();
    INSERT INTO konaklama (rezervasyon_id, gercek_giris, gercek_cikis, personel_id)
    VALUES (v_rez_id, TIMESTAMP(DATE_SUB(CURDATE(), INTERVAL 2 DAY), '14:00:00'), NULL, 2);
    SET v_kon_id = LAST_INSERT_ID();
    INSERT INTO konaklama_hizmeti (konaklama_id, ek_hizmet_id, adet, birim_fiyat, tarih)
    VALUES (v_kon_id, 1, 2, 350.00, DATE_SUB(NOW(), INTERVAL 1 DAY));

    INSERT INTO rezervasyon (misafir_id, oda_id, giris_tarihi, cikis_tarihi, kisi_sayisi, durum, olusturma_tarihi)
    VALUES (4, 4, DATE_SUB(CURDATE(), INTERVAL 3 DAY), CURDATE(), 2, 'onayli', DATE_SUB(NOW(), INTERVAL 9 DAY));
    SET v_rez_id = LAST_INSERT_ID();
    INSERT INTO konaklama (rezervasyon_id, gercek_giris, gercek_cikis, personel_id)
    VALUES (v_rez_id, TIMESTAMP(DATE_SUB(CURDATE(), INTERVAL 3 DAY), '15:00:00'), NULL, 3);
    SET v_kon_id = LAST_INSERT_ID();
    INSERT INTO konaklama_hizmeti (konaklama_id, ek_hizmet_id, adet, birim_fiyat, tarih)
    VALUES (v_kon_id, 2, 1, 900.00, DATE_SUB(NOW(), INTERVAL 1 DAY));
END$$

DELIMITER ;

CALL sp_seed_rezervasyon();
DROP PROCEDURE sp_seed_rezervasyon;

-- 8. Oda durumlarini tutarli hale getir
UPDATE oda SET durum = 'bos' WHERE durum <> 'bakimda';

UPDATE oda o
JOIN rezervasyon r ON r.oda_id = o.id
JOIN konaklama k ON k.rezervasyon_id = r.id
SET o.durum = 'dolu'
WHERE k.gercek_cikis IS NULL;

-- 9. Ornek temizlik kayitlari
INSERT INTO temizlik_kaydi (oda_id, personel_id, tarih, durum)
SELECT
    o.id,
    5 + (o.id MOD 4), -- kat gorevlileri (id 5,6,7,8)
    DATE_SUB(NOW(), INTERVAL (1 + (o.id MOD 5)) DAY),
    'tamamlandi'
FROM oda o
WHERE o.durum <> 'bakimda';

-- 10. Ozet kontrol
SELECT
    (SELECT COUNT(*) FROM oda) AS oda_sayisi,
    (SELECT COUNT(*) FROM misafir) AS misafir_sayisi,
    (SELECT COUNT(*) FROM rezervasyon) AS rezervasyon_sayisi,
    (SELECT COUNT(*) FROM konaklama) AS konaklama_sayisi,
    (SELECT COUNT(*) FROM konaklama WHERE gercek_cikis IS NULL) AS aktif_konaklama,
    (SELECT COUNT(*) FROM odeme) AS odeme_sayisi,
    (SELECT COUNT(*) FROM islem_log) AS log_sayisi;

