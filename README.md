# devmfc AT01 OBEX test (obexpushd)

Setup **test-only** untuk menerima file lewat **Bluetooth OBEX Object Push** di
Advan AT01 / Akari AX810 (devmfc Debian Trixie, kernel `6.18.64-meson64`).

Repo ini **bukan bagian dari image produksi** `devmfc-at01-wifi-image`. Isinya hanya
file konfigurasi dan skrip untuk memasang/mengembalikan layanan tes di box live.

## Komponen

- Paket: `obexpushd` (+ deps `libopenobex2`, `libusb-1.0-0`) dan `bluez-tools`
  (menyediakan `bt-agent`).
- `/usr/bin/obexpushd -n -d -Bhci0 -o /srv/bluetooth-inbox`
  - **Tanpa `-A`**. Opsi `-A` memaksa pairing/MITM untuk transport Bluetooth;
    bond hasil Just Works (unauthenticated link key) akan ditolak kernel dan HP
    menampilkan "Incorrect PIN"/gagal transfer.
- Unit `obexpushd.service` dengan `ExecStartPre` menunggu `hci0` UP dan `/run/sdp`.
- Drop-in `bluetooth.service.d/10-compat-sdp.conf`:
  `ExecStart=/usr/libexec/bluetooth/bluetoothd -C` agar `/run/sdp` tersedia dan
  `obexpushd` bisa mendaftarkan layanan SDP OPP (RFCOMM channel 9).
- `bt-agent-test.service` + `/usr/local/sbin/bt-agent-pty.py`:
  menjalankan `bt-agent -c NoInputNoOutput` di dalam PTY dan otomatis menjawab
  `yes` / `0000`. Agent diperlukan untuk pairing ulang dari HP.
- `/etc/bluetooth/main.conf`: `JustWorksRepairing = always` (default `never`),
  supaya permintaan re-pairing dari HP saat bond tidak cocok tidak langsung ditolak.
  Dengan `NoInputNoOutput` + Just Works, HP tidak menampilkan angka konfirmasi.
- Direktori inbox: `/srv/bluetooth-inbox`.

## Pemasangan

Jalankan sebagai root di box (lihat `scripts/install.sh`):

```sh
./scripts/install.sh
```

Setelah reboot, aktifkan discoverable/pairable (timeout 3600 detik, tidak
persisten setelah reboot):

```sh
bluetoothctl power on
bluetoothctl discoverable on
bluetoothctl pairable on
```

Lalu di HP: pairing ke `tvbox` bila belum, kemudian kirim file via
File Manager -> Share -> Bluetooth -> `tvbox`.

## Rollback

```sh
./scripts/rollback.sh
```

Skrip rollback:

1. stop + disable `obexpushd.service`, `bt-agent-test.service`, hapus unit dan symlink-nya
2. hapus drop-in `10-compat-sdp.conf` (dan direktori kosongnya)
3. hapus `/usr/local/sbin/bt-agent-pty.py` dan `/var/log/bt-agent-pty.log`
4. purge `obexpushd` dan `bluez-tools`, lalu `apt-get autoremove --purge`
5. kembalikan `/etc/bluetooth/main.conf` dari backup
6. kembalikan `/var/lib/bluetooth` dari backup (menghapus bond tes)
7. `daemon-reload`, `reset-failed`, restart `bluetooth.service`

File yang sudah diterima di `/srv/bluetooth-inbox` **tidak** dihapus oleh rollback.

Skrip memakai backup di `/root/obex-backup/` (dibuat saat pemasangan awal):

- `etc-bluetooth/main.conf` - `main.conf` asli
- `var-lib-bluetooth/` - isi `/var/lib/bluetooth` sebelum tes OBEX
- `dpkg-selections.txt`, `dpkg-status` - keadaan paket sebelum tes

## Bukti uji (18 Des 2026)

Contoh file yang diterima di `/srv/bluetooth-inbox`:

| File | Ukuran | SHA256 |
|---|---:|---|
| `EBook Dzikir Pagi Petang.pdf` | 1.747.694 | `b90e818a7700b8c6568c480f9d8b175adea99bb44915889c845f424670d709dd` |
| `Picture1.png` | 7.255 | `edcc06b944f028ff491ee7144ba6d0925113d742060c0a760fec3e9d86c94d79` |

- File PDF valid (`%PDF-1.4`, ada `%%EOF`).
- Log `obexpushd`: `Creating file ...` -> `OBEX_CMD_PUT` response code 0 ->
  `OBEX_CMD_DISCONNECT` response code 0.
- Setelah reboot box, transfer langsung memakai bond tersimpan: capture `btmon`
  menunjukkan `Link Key Request` dijawab `Link Key Request Reply`, tanpa
  `User Confirmation Request` / `Simple Pairing Complete` (tidak ada pairing ulang
  atau prompt PIN).

## Catatan keamanan

Ini penerima file terbuka tanpa autentikasi tambahan, hanya untuk tes di jaringan
pribadi. Jangan dipakai sebagai layanan permanen.
