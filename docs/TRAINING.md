# Panduan Pelatihan Model TFLite SiKong (`docs/TRAINING.md`)

Panduan ini menjelaskan cara melatih model deteksi penyakit dan hama singkong secara offline menggunakan foto lapangan yang dikumpulkan petani melalui aplikasi **SiKong**.

---

## 1. Syarat Minimal Dataset

- Kumpulkan minimal **100 foto per kategori** (dapat disesuaikan di menu **Hama > Dataset Foto > Target**).
- Kategori **`sehat` (Tanaman Sehat)** wajib dikumpulkan agar model dapat membedakan daun sehat dari daun sakit.
- Ikuti panduan pengambilan foto di aplikasi: jarak ±30 cm, cahaya merata tanpa bayangan, fokus pada gejala, ambil daun atas & bawah, dan latar belakang sederhana.

---

## 2. Menyiapkan Folder Dataset

1. Ekspor cadangan `.zip` dari aplikasi (**Profil > Cadangkan Data**) dan ekspor **Manifest Dataset (JSON)** dari menu **Hama > Dataset Foto**.
2. Susun foto ke dalam folder berdasarkan `manual_label` seperti struktur berikut:

```text
dataset_singkong/
├── sehat/
│   ├── foto_001.jpg
│   └── ...
├── tungau_merah/
├── kutu_putih/
├── hawar_bakteri/
├── busuk_akar/
├── virus_mosaik/
└── babi_tikus/
```

---

## 3. Instalasi Python & TensorFlow di Komputer

Pastikan Python 3.10 atau 3.11 terpasang, lalu instal dependensi:

```bash
pip install tensorflow pillow
```

---

## 4. Menjalankan Pelatihan Model

Jalankan skrip `tools/train_tflite.py`:

```bash
# Menggunakan MobileNetV2 (ringan & cepat untuk HP Android kelas menengah)
python tools/train_tflite.py --data_dir ./dataset_singkong --arch mobilenetv2 --epochs 20 --output_dir ./build_model

# Atau menggunakan EfficientNetB0
python tools/train_tflite.py --data_dir ./dataset_singkong --arch efficientnet --epochs 20 --output_dir ./build_model
```

Hasil yang dihasilkan di folder `./build_model/`:
- `sikong_pest_model.tflite` — file model terkompresi (float16) siap offline di Android.
- `labels.txt` — urutan daftar kelas yang sesuai indeks output model.
- `model_metadata.json` — ringkasan akurasi validasi dan ukuran input.

---

## 5. Cara Mengaktifkan di Aplikasi SiKong (Saat Model Sudah Siap)

1. Salin `sikong_pest_model.tflite` dan `labels.txt` ke `assets/ml/`.
2. Daftarkan asset di `pubspec.yaml` dan tambahkan plugin `tflite_flutter`.
3. Ubah flag `AppConfig.aiModelEnabled = true` di `lib/config/app_config.dart`.
4. Uji akurasi langsung di kebun bersama PPL sebelum dipakai penuh oleh kelompok tani.
