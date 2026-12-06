#!/usr/bin/env bash
set -e

echo "[*] Configuring BlueZ AutoEnable=true..."
if grep -q "^#\?AutoEnable" /etc/bluetooth/main.conf 2>/dev/null; then
  sed -i 's/^#\?AutoEnable.*/AutoEnable=true/' /etc/bluetooth/main.conf
else
  printf "\n[Policy]\nAutoEnable=true\n" >> /etc/bluetooth/main.conf
fi

echo "[*] Installing aic-bluetooth.service..."
cat << 'UNIT' > /etc/systemd/system/aic-bluetooth.service
[Unit]
Description=AIC8800 Bluetooth UART Initialization & Wake Service
After=syslog.target network.target
Before=bluetooth.service bluetooth.target
PartOf=bluetooth.service

[Service]
Type=forking
ExecStartPre=/usr/sbin/rfkill unblock bluetooth
ExecStartPre=/bin/sh -c 'echo 0 > /proc/bluetooth/sleep/lpm 2>/dev/null || true'
ExecStartPre=/bin/sh -c 'echo 0 > /proc/bluetooth/sleep/btwrite 2>/dev/null || true'
ExecStartPre=/bin/sleep 1
ExecStartPre=/bin/sh -c 'echo 1 > /proc/bluetooth/sleep/btwrite 2>/dev/null || true'
ExecStartPre=/bin/sleep 1
ExecStart=/usr/bin/hciattach -s 1500000 /dev/ttyS1 any 1500000 flow nosleep
ExecStartPost=/bin/sleep 2
ExecStartPost=/bin/sh -c '/usr/bin/hciconfig hci0 down 2>/dev/null || true'
Restart=on-failure
RestartSec=3

[Install]
WantedBy=multi-user.target bluetooth.service
UNIT

chmod +x /tmp/blefix-repo/blefix.sh
systemctl daemon-reload
systemctl enable aic-bluetooth.service bluetooth.service
systemctl stop bluetooth.service aic-bluetooth.service || true
killall -9 hciattach 2>/dev/null || true
systemctl start aic-bluetooth.service
systemctl start bluetooth.service
sleep 2
bluetoothctl show | grep -E "Controller|Powered"
