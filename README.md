# SilecekQR & ParkAsistan

Atatürk Üniversitesi Bilgisayar Mühendisliği — Mobil Programlama Dönem Projesi (2026-2027 Güz)

Araç sahiplerinin telefon numaralarını paylaşmadan cam etiketi üzerinden uyarı alabildiği,
park yerini GPS + fotoğrafla kaydedip otopark süresini takip edebildiği ve araç bakımlarını
matematiksel bir sağlık skoruyla izleyebildiği Flutter (Android) uygulaması.

## Gereksinimler

- Flutter 3.50 veya üstü (Material bileşenleri `material_ui` paketinden gelir)
- Android SDK: compileSdk 37, minSdk 24 (Android 7.0+)
- Gerçek cihaz önerilir (kamera, GPS ve titreşim emülatörde sınırlıdır)

## Çalıştırma

```bash
flutter pub get
flutter run                     # bağlı telefonda çalıştırır
flutter test                    # 26 birim/veritabanı/arayüz testi
flutter build apk --release     # build/app/outputs/flutter-apk/app-release.apk
```

## Klasör yapısı (3 kişilik modüler mimari)

```
lib/
├── main.dart                         5 sekmeli ana iskelet
├── core/                             Ortak katman
│   ├── database_service.dart         SQLite, 4 tablo tam CRUD + örnek veri
│   ├── notification_service.dart     Yerel bildirim + titreşim
│   ├── app_theme.dart, app_state.dart, db_listener.dart, ui_helpers.dart
├── models/                           vehicle, maintenance_record, qr_alert, parking_session
├── mod1_arac_bakim/                  1. Öğrenci
│   ├── dashboard_screen.dart         EKRAN 1: Ana Pano & Araç Seçici
│   ├── maintenance_screen.dart       EKRAN 5: Periyodik Bakım & Masraf Takip
│   ├── vehicle_form_screen.dart, maintenance_form_screen.dart, vehicle_selector.dart
│   ├── health_score.dart             Araç Bakım Sağlık Skoru algoritması
│   └── maintenance_reminders.dart    Bakım bildirimleri
├── mod2_silecek_qr/                  2. Öğrenci
│   ├── qr_label_alert_center_screen.dart  EKRAN 2: Etiket & Uyarı Merkezi
│   ├── qr_scanner_screen.dart        EKRAN 3: Kamera QR Tarayıcı & Bildirim Gönderme
│   ├── camera_scan_page.dart, alert_send_screen.dart, alert_card.dart, alert_replies.dart
└── mod3_park_asistan/                3. Öğrenci
    ├── park_assistant_screen.dart    EKRAN 4: GPS ParkAsistan & Otopark Sayacı
    ├── park_form_screen.dart, location_helper.dart, parking_alarms.dart
    ├── haversine.dart                Haversine mesafe formülü
    └── tariff_calculator.dart        Otopark tarife hesabı
test/
├── algorithms_test.dart              Haversine, sağlık skoru, tarife, plaka
├── database_test.dart                4 tablo CRUD, CASCADE, kalıcılık
└── widget_test.dart                  Ekranlar, form doğrulama, QR uyarı akışı
```

## Sınıf demosu (24.12.2026) — önerilen akış

1. **Pano:** Örnek araç "25 ATU 2026" ve sağlık skoru (51 – Dikkat) görünür. KM güncelle → skor değişir.
2. **Bakım:** Yeni bakım ekle, "Tamamlandı" işaretle (skor yükselir), kategori filtresi, toplam TL. Sağ üstteki zil → bakım bildirimleri.
3. **SilecekQR:** Etiketi projeksiyonda veya kâğıtta göster.
4. **Tarayıcı:** "Kamerayla QR Okut" ile etiketi okut → "Çıkışımı Kapatıyorsunuz" → telefon titrer, bildirim gelir.
   "Demo: Araç sahibi olarak yanıtla" → "5 Dk" → Tarayıcı sekmesinde kart yeşile döner.
5. **Park:** "Buraya Park Ettim" → GPS + fotoğraf + 60 dk tarife → canlı sayaç ve mesafe radarı.
   "Demo: 5 Saniyede Tarife Bildirimi Tetikle" → 5 sn sonra sesli bildirim. "Google Maps ile Yürüyüş Rotası".

Not: Veriler cihazdaki SQLite veritabanında tutulur; QR uyarı akışı tek telefonda hem
gönderen hem araç sahibi rolüyle gösterilir. İki ayrı telefon arasında canlı iletişim için
`qr_alerts` tablosunun Firebase Firestore'a taşınması gerekir (projede yoktur).
