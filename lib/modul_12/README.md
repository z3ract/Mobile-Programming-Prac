# Modul 12: Akses Lokasi dengan GPS di Flutter

## Deskripsi & Topik
Modul ini mempelajari cara mengakses sensor lokasi perangkat menggunakan GPS pada Flutter:
* Memeriksa dan meminta izin akses lokasi perangkat (LocationPermission) secara runtime.
* Membaca koordinat lintang (latitude) dan bujur (longitude) saat ini menggunakan package geolocator.
* Menerjemahkan koordinat geografis menjadi nama jalan, kelurahan, dan kota menggunakan teknik reverse geocoding via package geocoding.

---

## Struktur Berkas
```text
lib/modul_12/
├── praktikum/
│   └── main.dart        # Implementasi pembacaan GPS dan Geocoding lokasi
└── README.md
```

---

## Panduan Menjalankan Program

Pastikan berada di direktori root proyek (master_repo):

```bash
flutter run -t lib/modul_12/praktikum/main.dart
```
