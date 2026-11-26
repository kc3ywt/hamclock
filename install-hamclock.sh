#!/bin/bash
# Install HamClock (framebuffer version, 1600x960) on an ASL3 Raspberry Pi 5
# for a 1080p TV, using the hamclock.com backend.
# Run with:  sudo bash install-hamclock.sh
set -e

if [ "$EUID" -ne 0 ]; then
  echo "Please run with sudo: sudo bash $0"
  exit 1
fi

SIZE="1600x960"
BACKEND="hamclock.com:80"
CMDLINE="/boot/firmware/cmdline.txt"
VIDEO="video=HDMI-A-1:1920x1080@60"

echo "== Installing build tools =="
apt update
apt install -y build-essential unzip curl

echo "== Downloading HamClock source =="
BUILD_DIR=$(mktemp -d /tmp/hamclock-build.XXXX)
cd "$BUILD_DIR"
curl -fOL https://hamclock.com/ham/HamClock/ESPHamClock.zip
unzip -q ESPHamClock.zip
cd ESPHamClock

echo "== Building hamclock-fb0-$SIZE (takes a few minutes) =="
make -j4 "hamclock-fb0-$SIZE"
make install

echo "== Setting Pi output to 1080p =="
if grep -q "video=HDMI-A-1" "$CMDLINE"; then
  echo "cmdline.txt already has a video= setting for HDMI-A-1, leaving it alone."
else
  cp "$CMDLINE" "$CMDLINE.bak-hamclock"
  sed -i "1 s|\$| $VIDEO|" "$CMDLINE"
  echo "Added '$VIDEO' (backup saved as $CMDLINE.bak-hamclock)"
fi

echo "== Creating HamClock service =="
cat > /etc/systemd/system/hamclock.service <<EOF
[Unit]
Description=HamClock
After=network-online.target
Wants=network-online.target

[Service]
ExecStart=/usr/local/bin/hamclock -b $BACKEND
Restart=always
RestartSec=10
User=root

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable hamclock

echo "== Turning off the text login on the screen (SSH still works) =="
systemctl disable getty@tty1 || true

echo
echo "Done. Reboot to start HamClock on the TV:  sudo reboot"
echo "Check it later with:  systemctl status hamclock"
