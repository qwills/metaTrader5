# BollingerTable 3.00

Indikator MT5 dengan tiga garis Bollinger Bands pada chart dan tabel middle BB
multi-timeframe. Garis dan nilai middle memakai handle indikator native MT5.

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

## Siklus hidup tabel

`BollingerTable.mq5` mengatur input, init/deinit, timer dan buffer gambar.
`BollingerData.mqh` mengelola handle native, `BollingerSignal.mqh` menentukan warna
sinyal, dan `BollingerTableView.mqh` mengelola tabel.

Timer pertama membangun tabel, biasanya sekitar satu detik setelah init. Saat
timeframe berubah atau indikator dilepas, instance lama menghapus objek dengan
prefiksnya sendiri. Timer pertama pada timeframe baru membangun tabel baru dengan
prefiks berbeda. Nilai awal menampilkan `Loading...` hingga pembacaan berhasil.
Saat mulai, indikator juga membersihkan salinan tabel dari chart lain dan objek
lama yang penanda kepemilikannya sudah hilang. Tabel lama dengan penanda yang
masih tercatat dipertahankan karena bisa dimiliki indikator lain.

Nilai dan warna sukses terakhir hanya tersimpan di memori instance. Jika
pembacaan gagal, nilai tersebut dipertahankan dan ditandai ` *` setelah tiga
detik. Tooltip menampilkan waktu pembaruan lokal dan status data. Ketika nilai
dan warna tetap, timestamp tooltip diperbarui paling sering setiap lima detik.
Garis Bollinger Bands tetap tersedia jika sumber data tabel atau GUI belum siap.

Refresh satu detik mengirim perubahan teks, warna, dan tooltip yang diperlukan.
Audit lima detik memeriksa objek tabel yang hilang dan perubahan yang gagal
diterapkan. Build tabel diperiksa pada timer berikutnya. Log Experts mencatat
inisialisasi versi 3.00 dan jumlah objek yang dihapus saat deinit.

## Instalasi dan validasi

1. MT5: **File > Open Data Folder**.
2. Salin **seluruh folder BollingerTable** ke `MQL5/Indicators/`, termasuk keempat
   file source: `BollingerTable.mq5`, `BollingerData.mqh`, `BollingerSignal.mqh`,
   dan `BollingerTableView.mqh`. Ketiga header berada di folder yang sama.
3. Buka `BollingerTable.mq5` di MetaEditor, tekan **F7**.
4. Tambahkan melalui Navigator. Instance lama bisa mempertahankan Inputs lama;
   gunakan Reset bila ingin kembali ke default.

Jalankan `python3 tests/check_bollinger_table.py` dari root workspace. Runner
mengompilasi seluruh source/header melalui adapter C++ dan antrean chart simulasi.
Tes mencakup lazy SMA/reuse handle chart, tujuh applied price, retry creation,
release tepat sekali, warm-up, salinan parsial, nilai tidak valid, perubahan candle
saat sampling, klasifikasi cross/toleransi numerik, init failure, salinan buffer
penuh/inkremental/reset, serta penghapusan tabel saat pindah timeframe, isolasi beberapa instance,
pembersihan objek yatim dan perbaikan layout.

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
