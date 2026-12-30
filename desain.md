# Desain — MotoTrack

## Arah visual
- Bahasa Indonesia, panel aktivitas motor bergaya Liquid Glass dengan latar navy bergradasi, kartu kaca transparan, dan sorotan tipis.
- Palet bersama RaceBox: cyan `#7DE6FF` dan violet `#B6A5FF` di atas navy `#090E1B`.
- Identitas mandiri MotoTrack; jangan memakai ikon atau aset RaceBox.

## Layar Perjalanan
1. Header MotoTrack dengan status Siap/Rekam.
2. Kartu motor yang dapat diketuk untuk mengubah merek dan tipe.
3. Pilihan jenis perjalanan Touring atau Biasa.
4. Status GPS dan akurasi.
5. Pratinjau peta jalan OpenStreetMap yang mengikuti posisi GPS, menampilkan garis rute langsung, marker posisi, atribusi, kontrol perbesar, dan tombol kembali ke lokasi.
6. Kecepatan saat ini.
7. Kartu metrik jarak, rata-rata, durasi, dan waktu bergerak.
8. Tombol Aktifkan GPS, Mulai Perjalanan, atau Selesaikan Perjalanan.
9. Catatan privasi dan keselamatan.

## Layar Aktivitas
- Daftar perjalanan terbaru.
- Tiap kartu menampilkan motor, kategori touring, tanggal, jarak, durasi, rata-rata, waktu bergerak, kecepatan maksimum, dan tindakan Bagikan.
- Peta rute ditampilkan di tiap aktivitas dan bisa diperbesar.
- Bagikan membuka pratinjau kartu vertikal 9:16 dengan peta rute, motor, kategori, jarak, durasi, rata-rata, waktu bergerak, dan top speed.
- Aksi pada pratinjau: simpan PNG ke Galeri atau bagikan PNG ke aplikasi lain.
- Empty state menjelaskan cara memulai rekaman.

## Interaksi
- GPS hanya aktif setelah tindakan pengguna; selama rekaman, notifikasi foreground menjelaskan bahwa GPS sedang digunakan.
- Nama motor dan kategori dikunci ketika rekaman sedang berlangsung.
- Jarak dan waktu bergerak dihitung dari sampel GPS yang akurasinya memadai; rata-rata dihitung dari jarak/waktu bergerak.
- Hasil dibagikan sebagai ringkasan teks melalui Android share sheet.
