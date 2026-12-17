# Modul 13: Operasi CRUD (Create, Read, Update, Delete) di Flutter dengan REST API

## Deskripsi & Topik
Modul ini mempelajari implementasi lengkap operasi basis data jarak jauh (remote database) menggunakan arsitektur RESTful API pada Flutter:
* Create (POST): Mengirimkan data formulir baru ke server backend.
* Read (GET): Mengambil dan menampilkan daftar koleksi data dari server.
* Update (PUT / PATCH): Memperbarui data yang telah tersimpan di server.
* Delete (DELETE): Menghapus entitas data dari server.
* Menangani status kode respon HTTP (200 OK, 201 Created, 400 Bad Request, 404 Not Found).

---

## Struktur Berkas
```text
lib/modul_13/
├── praktikum/
│   └── main.dart        # Implementasi antarmuka dan service CRUD API
└── README.md
```

---

## Panduan Menjalankan Program

Pastikan berada di direktori root proyek (master_repo):

```bash
flutter run -t lib/modul_13/praktikum/main.dart
```
