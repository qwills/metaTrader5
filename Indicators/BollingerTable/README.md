# BollingerTable 2.01

Indikator MT5 dengan tiga garis Bollinger Bands pada chart dan tabel middle BB
multi-timeframe. Versi 2.00 memisahkan lifecycle, data native, dan tampilan tabel;
SMA tabel tidak lagi dihitung manual.

Default BB: **periode 20**, **deviasi 2**, **shift 0**, **Close**. Warna garis dapat
dipilih: upper Red, middle DodgerBlue, lower Green. Default tabel di **X=20, Y=125**
pixel dari kiri atas, font 10 (rentang 8–16), judul `BB`.

Timeframe dipilih melalui `InpShowM1`, `InpShowM5`, `InpShowM15`, `InpShowM30`,
`InpShowH1`, `InpShowH4`, `InpShowD1`, `InpShowW1`, `InpShowMN1`. Default hanya
**M15, M30, H1, H4** aktif. Tinggi tabel mengikuti pilihan tanpa baris kosong.
Jika semua nonaktif, tabel/timer tidak dibuat dan garis BB tetap berjalan.
Untuk beberapa instance pada chart yang sama, pilih posisi yang berbeda.

## Data dan warna

- **Garis chart:** satu `iBands()` native. `OnCalculate()` menyalin middle, upper,
  lower melalui `CopyBuffer()`. Setelah pemuatan awal, biasanya hanya satu candle
  per tick, atau dua saat bar baru. Reset histori memerlukan salinan yang sesuai.
- **Middle tabel:** `iMA()` native dengan `MODE_SMA`, periode/applied price yang
  sama dan shift 0. Handle dibuat sekali, lazily pada timer, hanya untuk TF aktif.
- Jika TF tabel sama dengan chart, tabel meminjam buffer 0 handle `iBands()` chart;
  tidak dibuat handle SMA tambahan. Default memerlukan tiga SMA tambahan ketika
  TF chart termasuk empat TF tabel; empat jika TF chart tidak termasuk pilihan.
- `CopyBuffer()` mengambil dua nilai middle (shift 1/0), sedangkan `CopyRates()`
  mengambil dua candle untuk Close dan identitas candle. Kedua candle dibaca lagi
  setelah salinan middle, untuk menolak perubahan waktu/OHLC/tick volume selama
  pembacaan. Data parsial, `EMPTY_VALUE`, NaN, belum siap atau tidak sinkron ditolak.
- Pembacaan terpisah tetap **bukan snapshot tick atomik** dan tidak membuktikan
  jadwal kalkulasi native. Bila perubahan teramati, nilai baru ditunda sampai
  refresh berikutnya. Tidak ada asumsi bahwa CopyRates selalu lebih baru dari CopyBuffer.

Tabel memakai **candle berjalan** dan diperbarui setiap satu detik. Garis mengikuti
tick. Timer tidak menjamin latensi maksimal satu detik ketika terminal sibuk.

| Warna nilai middle | Kondisi |
| --- | --- |
| Hijau | Close di atas middle |
| Merah | Close di bawah middle |
| Biru | Close shift 1 <= middle shift 1, Close shift 0 > middle shift 0 |
| Oranye | Close shift 1 >= middle shift 1, Close shift 0 < middle shift 0 |
| Abu-abu | Close setara middle, atau data awal belum tersedia |

Cross mendapat prioritas atas hijau/merah. Pembandingnya candle sebelumnya, bukan
tick sebelumnya; sinyal bisa muncul/hilang sebelum candle berjalan tutup.
Pembandingan memakai angka mentah dengan toleransi relatif delapan machine epsilon
untuk menetralkan galat native MA di tingkat bit terakhir, tanpa pembulatan ke digit
simbol. Nilai tampilan mengikuti `_Digits`.

## Lifecycle, cache dan pemulihan

`BollingerTable.mq5` mengatur input, init/deinit, timer dan buffer gambar.
`BollingerData.mqh` memiliki seluruh handle native dan pemeriksaan data.
`BollingerSignal.mqh` mengklasifikasikan sinyal. `BollingerTableView.mqh` mengurus
objek, cache tampilan dan pemulihan saat reload.

Init hanya menyiapkan buffer/handle chart dan timer, tanpa panggilan objek grafis
atau histori tabel. Tabel baru dibuat pada timer pertama, sekitar satu detik setelah
init. Kegagalan GUI atau satu handle SMA tidak menonaktifkan garis BB. Pembuatan
SMA yang gagal dicoba lagi paling sering setiap lima detik, dengan log kegagalan awal.
Data yang belum siap dicoba lagi setiap refresh tanpa membuat ulang handle valid.

`Loading...` hanya untuk baris tanpa cache valid. Jika pembaruan gagal, nilai dan
warna valid terakhir dipertahankan. Sesudah minimal **3 detik** sejak pembaruan sukses,
nilai mendapat ` *`; tooltip menunjukkan waktu pembaruan lokal dan Live/Waiting.
Tanda hilang setelah pembacaan kembali berhasil. Koneksi terputus dianggap menunggu data.

Saat timeframe berubah, tabel/checkpoint dipertahankan. Deinit tidak memanggil
API objek chart, menghapus objek, membaca getter atau memaksa redraw. Satu terminal
global sementara per instance menyimpan status kepemilikan (tidak ditulis ke disk).
Timer instance berikutnya mengklaim tabel melalui compare-and-set dan memvalidasi
cache numerik, warna, timestamp, simbol serta pengaturan; handle integer lama tidak
pernah dipakai ulang. Beberapa perpindahan sebelum timer tetap mempertahankan cache.
Jika simbol berubah, cache simbol lama dibuang pada timer pertama.

Cache numerik terpisah dari teks yang terlihat. Kandidat rusak dibuang dan pencarian
berlanjut. Klaim yang sementara gagal dicoba lagi tanpa menghapus tabel lama. Schema
cache 1.08 tetap didukung karena periode/harga/arti nilai middle tidak berubah.

## Tampilan dan efisiensi

Refresh biasa membandingkan teks/warna dengan cache perintah, sehingga tidak perlu
getter/find/scan objek. Perubahan dikirim berkelompok; tooltip/cache saja tidak memaksa
redraw. Jika nilai dan warna tetap, timestamp tooltip dan checkpoint diperbarui
paling sering setiap **5 detik** selama data tersedia. Saat data mulai gagal dibaca,
tooltip dan checkpoint memakai waktu sukses terakhir. Tanda stale tetap memakai
waktu sukses terakhir di memori; sesudah reload, usia awal mengikuti checkpoint
terakhir yang tersimpan. Layout tabel yang dipulihkan diperiksa pada timer pertama.
Audit setiap **5 detik** memeriksa properti aktual dan memulihkan objek hilang,
tipe salah atau perintah yang diterima tetapi gagal dieksekusi. Pemulihan ini bisa
menunggu audit berikutnya. Layout yang baru dibangun diperiksa pada timer selanjutnya.
Pembersihan memakai `ObjectDelete()` asynchronous untuk nama milik instance, tanpa
`ObjectsDeleteAll()`. Objek lain di chart tidak dihapus.

Dua candle dibaca sebelum dan sesudah middle: default empat TF menyalin total
**16 struktur candle dan 8 nilai middle per refresh**, tanpa loop SMA manual. Native
SMA tetap memakai CPU/memori terminal dan handle dibangun kembali saat reload; ini
penyederhanaan kode, bukan jaminan lebih cepat daripada 1.08. Peningkatan performa
harus dibuktikan lewat pengujian A/B Windows. MT5 tetap boleh melakukan repaint chart.

Experts/Journal mencatat `BollingerTable 2.01: initialized` saat init berhasil.
Kegagalan init mencatat tahap dan error terminal. Perbaikan GUI yang belum selesai
dicatat paling sering sekali setiap 30 detik sambil dicoba ulang.

## Instalasi dan validasi

1. MT5: **File > Open Data Folder**.
2. Salin **seluruh folder BollingerTable** ke `MQL5/Indicators/`, termasuk keempat
   file source: `BollingerTable.mq5`, `BollingerData.mqh`, `BollingerSignal.mqh`,
   dan `BollingerTableView.mqh`. Dua header tambahan wajib ada di folder yang sama.
3. Buka `BollingerTable.mq5` di MetaEditor, tekan **F7**.
4. Tambahkan melalui Navigator. Instance lama bisa mempertahankan Inputs lama;
   gunakan Reset bila ingin kembali ke default.

Jalankan `python3 tests/check_bollinger_table.py` dari root workspace. Runner
mengompilasi seluruh source/header melalui adapter C++ dan antrean chart simulasi.
Tes mencakup lazy SMA/reuse handle chart, tujuh applied price, retry creation,
release tepat sekali, warm-up, salinan parsial, nilai tidak valid, perubahan candle
saat sampling, klasifikasi cross/toleransi numerik, init failure, salinan buffer
penuh/inkremental/reset, serta seluruh regresi cache/layout/lifecycle 1.08.

Adapter bukan compiler MQL5 dan tidak membuktikan rendering, jadwal perhitungan,
latensi atau kalkulasi native di build terminal pengguna. **F7 dan uji GUI Windows
tetap diperlukan.** Cocokkan garis dengan BB bawaan serta tabel dengan SMA/BB middle
pada TF/applied price yang sama. Periksa perpindahan TF cepat, pergantian simbol,
koneksi terputus/pulih, beberapa instance, penghapusan objek, dan cleanup saat dilepas.
Profiling dilakukan per timeframe tetap; indikator dapat di-unload ketika TF diubah.
Indikator tidak mengirim order atau alert. ZIP tidak dibuat.

Referensi native: [iBands](https://www.mql5.com/en/docs/indicators/ibands),
[iMA](https://www.mql5.com/en/docs/indicators/ima),
[CopyBuffer](https://www.mql5.com/en/docs/series/copybuffer),
[CopyRates](https://www.mql5.com/en/docs/series/copyrates),
[setter objek asynchronous](https://www.mql5.com/en/docs/objects/objectsetstring).
