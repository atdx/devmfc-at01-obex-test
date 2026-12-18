#!/bin/sh
# Rollback setup OBEX test di box live (root). File di inbox tidak dihapus.
set -eu

BACKUP_DIR=/root/obex-backup

if [ "$(id -u)" != "0" ]; then
    echo "jalankan sebagai root" >&2
    exit 1
fi

systemctl disable --now obexpushd.service 2>/dev/null || true
systemctl disable --now bt-agent-test.service 2>/dev/null || true

rm -f /etc/systemd/system/obexpushd.service
rm -f /etc/systemd/system/multi-user.target.wants/obexpushd.service
rm -f /etc/systemd/system/bt-agent-test.service
rm -f /etc/systemd/system/multi-user.target.wants/bt-agent-test.service
rm -f /etc/systemd/system/bluetooth.service.d/10-compat-sdp.conf
rmdir /etc/systemd/system/bluetooth.service.d 2>/dev/null || true

rm -f /usr/local/sbin/bt-agent-pty.py
rm -f /tmp/bt-agent-pty.py
rm -f /var/log/bt-agent-pty.log

apt-get purge -y obexpushd bluez-tools 2>/dev/null || true
apt-get autoremove -y --purge 2>/dev/null || true

# Kembalikan konfigurasi Bluetooth asli
if [ -f "$BACKUP_DIR/main.conf.before-jw-repairing" ]; then
    cp -a "$BACKUP_DIR/main.conf.before-jw-repairing" /etc/bluetooth/main.conf
elif [ -f "$BACKUP_DIR/etc-bluetooth/main.conf" ]; then
    cp -a "$BACKUP_DIR/etc-bluetooth/main.conf" /etc/bluetooth/main.conf
fi

# Kembalikan state /var/lib/bluetooth (hapus bond tes)
if [ -d "$BACKUP_DIR/var-lib-bluetooth" ]; then
    rm -rf /var/lib/bluetooth
    mkdir -p /var/lib/bluetooth
    cp -a "$BACKUP_DIR/var-lib-bluetooth/." /var/lib/bluetooth/
    chmod 700 /var/lib/bluetooth
fi

systemctl daemon-reload
systemctl reset-failed 2>/dev/null || true
systemctl restart bluetooth.service || true

echo "Rollback selesai."
echo "File yang sudah diterima tetap ada di /srv/bluetooth-inbox."
