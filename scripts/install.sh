#!/bin/sh
# Pasang setup OBEX test di box live (root). Hanya untuk tes, bukan untuk image.
set -eu

REPO_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BACKUP_DIR=/root/obex-backup
INBOX=/srv/bluetooth-inbox

if [ "$(id -u)" != "0" ]; then
    echo "jalankan sebagai root" >&2
    exit 1
fi

mkdir -p "$BACKUP_DIR"

# Backup awal (sekali saja; jangan menimpa backup asli)
if [ ! -f "$BACKUP_DIR/etc-bluetooth/main.conf" ]; then
    mkdir -p "$BACKUP_DIR/etc-bluetooth"
    cp -a /etc/bluetooth/. "$BACKUP_DIR/etc-bluetooth/"
fi
if [ ! -d "$BACKUP_DIR/var-lib-bluetooth" ]; then
    mkdir -p "$BACKUP_DIR/var-lib-bluetooth"
    cp -a /var/lib/bluetooth/. "$BACKUP_DIR/var-lib-bluetooth/"
fi
if [ ! -f "$BACKUP_DIR/dpkg-selections.txt" ]; then
    dpkg --get-selections > "$BACKUP_DIR/dpkg-selections.txt"
    cp -a /var/lib/dpkg/status "$BACKUP_DIR/dpkg-status"
fi

# Paket
apt-get update
apt-get install -y --no-install-recommends obexpushd bluez-tools

# Direktori inbox
mkdir -p "$INBOX"
chmod 755 "$INBOX"

# Unit + script agent
install -D -m 644 "$REPO_DIR/files/etc/systemd/system/obexpushd.service" /etc/systemd/system/obexpushd.service
install -D -m 644 "$REPO_DIR/files/etc/systemd/system/bt-agent-test.service" /etc/systemd/system/bt-agent-test.service
install -D -m 644 "$REPO_DIR/files/etc/systemd/system/bluetooth.service.d/10-compat-sdp.conf" /etc/systemd/system/bluetooth.service.d/10-compat-sdp.conf
install -D -m 755 "$REPO_DIR/files/usr/local/sbin/bt-agent-pty.py" /usr/local/sbin/bt-agent-pty.py

# JustWorksRepairing = always
if grep -q '^#JustWorksRepairing = never$' /etc/bluetooth/main.conf; then
    sed -i 's/^#JustWorksRepairing = never$/JustWorksRepairing = always/' /etc/bluetooth/main.conf
elif ! grep -q '^JustWorksRepairing = always$' /etc/bluetooth/main.conf; then
    printf '\nJustWorksRepairing = always\n' >> /etc/bluetooth/main.conf
fi

systemctl daemon-reload
systemctl enable obexpushd.service bt-agent-test.service
systemctl restart bluetooth.service
# tunggu socket SDP
for i in $(seq 1 20); do [ -S /run/sdp ] && break; sleep 0.5; done
systemctl restart obexpushd.service
systemctl restart bt-agent-test.service
bluetoothctl power on || true
bluetoothctl discoverable on || true
bluetoothctl pairable on || true

echo "Selesai. Cek: systemctl status obexpushd bt-agent-test bluetooth"
echo "Inbox: $INBOX"
