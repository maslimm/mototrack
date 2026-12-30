# MotoTrack

Aplikasi Android mandiri untuk merekam perjalanan sepeda motor berbasis GPS. MotoTrack menyediakan statistik dan peta rute; **RaceBox adalah aplikasi terpisah** untuk drag run dan tidak diubah oleh MotoTrack.

## Fitur

- Simpan nama motor dan pilih kategori Touring atau Perjalanan biasa.
- Rekam jarak, durasi, waktu bergerak, kecepatan rata-rata, dan top speed.
- Pratinjau peta jalan OpenStreetMap yang mengikuti posisi GPS serta garis rute langsung.
- Riwayat aktivitas dan peta rute yang disimpan secara lokal.
- Buat kartu aktivitas vertikal; simpan PNG ke Galeri atau bagikan lewat Android share sheet.
- Rekaman dapat berlanjut saat layar terkunci melalui notifikasi layanan Android.
- Antarmuka bergaya Liquid Glass dengan aksen cyan dan violet.

> Statistik adalah estimasi GPS dan dapat dipengaruhi sinyal serta perangkat. Peta jalan memerlukan koneksi internet. Siapkan HP sebelum berkendara; jangan mengoperasikan aplikasi saat motor berjalan.

## Persyaratan

- Flutter 3.47 atau lebih baru (Dart 3.14+).
- Android SDK dan perangkat Android dengan layanan lokasi.
- Koneksi internet untuk memuat tile peta OpenStreetMap.

## Menjalankan

Dari folder repository:

```powershell
flutter pub get
flutter run
```

Berikan izin lokasi presisi saat diminta. Jika posisi belum ditemukan, aktifkan lokasi perangkat dan tunggu di area terbuka. Rekaman GPS menampilkan notifikasi Android selama perjalanan.

## Tes dan pemeriksaan

```powershell
flutter analyze
flutter test
```

## Build APK

```powershell
flutter build apk --release
```

APK tersedia di `build/app/outputs/flutter-apk/app-release.apk`.

## Peta dan privasi

Peta menggunakan tile OpenStreetMap dan menampilkan atribusi kontributor. Tile memerlukan internet dan tunduk pada [kebijakan penggunaan tile OpenStreetMap](https://operations.osmfoundation.org/policies/tiles/). Geometri rute aktivitas disimpan lokal di perangkat; lokasi tidak dikirim ke server oleh aplikasi.

## Dokumen proyek

- [Product requirements](prod.md) — ruang lingkup dan kriteria penerimaan.
- [Desain](desain.md) — arah visual dan perilaku antarmuka.
