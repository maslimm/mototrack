# Product Requirements — MotoTrack

## Tujuan
MotoTrack adalah pencatat aktivitas berkendara motor sederhana: pengguna memilih motor dan menandai apakah perjalanan berupa touring, lalu menyimpan statistik perjalanan berbasis GPS.

## Kebutuhan MVP
- Profil lokal dengan nama/merek motor yang dapat diubah.
- Kategori Touring dan Perjalanan biasa dipilih sebelum mulai.
- Mulai/hentikan rekaman GPS dengan notifikasi layanan foreground yang terlihat selama rekaman.
- Hitung jarak, durasi total, waktu bergerak, kecepatan rata-rata saat bergerak, dan kecepatan maksimum.
- Simpan riwayat aktivitas di perangkat dan tampilkan motor, kategori, tanggal, serta statistik.
- Gambar rute GPS langsung saat merekam dan tampilkan kembali peta rute pada riwayat.
- Tampilkan pratinjau peta jalan pada layar perjalanan, ikuti posisi GPS, dan sediakan tampilan peta penuh untuk mengecek sekitar.
- Simpan geometri rute terkompresi hanya di perangkat; jangan sertakan titik rute dalam teks berbagi secara default.
- Tampilkan atribusi OpenStreetMap dan perjelas bahwa tile peta memerlukan internet.
- Bagikan ringkasan perjalanan lewat Android share sheet.
- Buat kartu aktivitas 9:16 berisi peta, jarak, durasi, kecepatan rata-rata/maksimum, motor, dan jenis perjalanan.
- Simpan kartu PNG ke Galeri Android atau bagikan sebagai gambar melalui share sheet.
- Tampilkan status/galat izin, layanan GPS, dan akurasi lokasi.
- Geometri rute disimpan lokal untuk menampilkan peta; lokasi tidak dikirim ke server.

## Kriteria penerimaan
- Tanpa izin lokasi, layar utama tetap terbuka dan menjelaskan cara mengaktifkan GPS.
- Rekaman hanya dapat dimulai jika posisi GPS baru, akurasi memadai, dan motor berhenti.
- Sampel dengan akurasi buruk, jeda terlalu panjang, atau lonjakan posisi tidak wajar tidak menambah jarak.
- Statistik jarak dan rata-rata kecepatan dihitung dari waktu bergerak; durasi total tetap mencakup waktu berhenti.
- Aktivitas tersimpan tetap ada setelah aplikasi dibuka ulang dan dapat dibagikan.
- Titik rute valid membentuk garis perjalanan dengan marker awal/akhir; aktivitas lama tanpa geometri rute tetap bisa dibuka.
- Peta memakai tile online dengan atribusi yang terlihat; ringkasan share tidak membocorkan koordinat.
- Kartu share dapat disimpan ke Galeri sebagai gambar dan dikirim ke aplikasi lain sebagai PNG.
- Rekaman bisa dihentikan dengan tindakan eksplisit pengguna.

## Batasan dan keselamatan
- Statistik adalah estimasi GPS, bukan pengukuran tersertifikasi.
- Ketersediaan pembaruan ketika layar terkunci dapat berbeda sesuai versi Android, izin, optimasi baterai, dan sinyal.
- HP dipasang dengan aman; pengguna tidak mengoperasikan aplikasi saat berkendara.
