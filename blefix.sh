#!/usr/bin/env bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[*] Configuring BlueZ AutoEnable=true..."
if grep -q "^#\?AutoEnable" /etc/bluetooth/main.conf 2>/dev/null; then
  sed -i 's/^#\?AutoEnable.*/AutoEnable=true/' /etc/bluetooth/main.conf
else
  printf "\n[Policy]\nAutoEnable=true\n" >> /etc/bluetooth/main.conf
fi

echo "[*] Unblocking Bluetooth and bringing up hci0..."
rfkill unblock bluetooth || true
echo 0 > /proc/bluetooth/sleep/lpm 2>/dev/null || true
echo 1 > /proc/bluetooth/sleep/btwrite 2>/dev/null || true

if ! hciconfig hci0 >/dev/null 2>&1; then
  echo "[*] hci0 not present yet, attaching /dev/ttyS1..."
  /usr/bin/hciattach -s 1500000 /dev/ttyS1 any 1500000 flow nosleep || true
  sleep 2
fi

hciconfig hci0 up || true

echo "[*] Installing persistent bluetooth wake service..."
cat << 'UNIT' > /etc/systemd/system/aic-bluetooth-wake.service
[Unit]
Description=AIC8800 Bluetooth Wake & Interface Up Service
After=bluetooth.service
Wants=bluetooth.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/sbin/rfkill unblock bluetooth
ExecStart=/bin/sh -c 'echo 0 > /proc/bluetooth/sleep/lpm 2>/dev/null || true'
ExecStart=/bin/sh -c 'echo 1 > /proc/bluetooth/sleep/btwrite 2>/dev/null || true'
ExecStart=/bin/sh -c '/usr/bin/hciconfig hci0 up 2>/dev/null || true'
ExecStart=/usr/bin/bluetoothctl power on

[Install]
WantedBy=multi-user.target
UNIT

chmod +x "$SCRIPT_DIR/blefix.sh"
systemctl daemon-reload
systemctl enable --now bluetooth.service aic-bluetooth-wake.service
systemctl restart bluetooth.service
sleep 2
bluetoothctl power on
bluetoothctl show | grep -E "Controller|Powered"
