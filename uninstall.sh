#!/bin/bash
# Removes what install.sh installed.
#
#   ./uninstall.sh               remove every component
#   ./uninstall.sh fn-lock
#
# Run it as your normal user. It asks for sudo when a component needs root.
set -euo pipefail

ALL=(fn-lock camera-key wake-boost ambient-sensor webcam-tuning npu-access keyboard-idle speaker-tuning icc-profile)

DESTDIR=${DESTDIR:-}
if [[ -n $DESTDIR ]]; then
  SUDO=()
  USER_HOME="$DESTDIR/home"
else
  SUDO=(sudo)
  USER_HOME="$HOME"
fi

sys_rm() { local f; for f in "$@"; do "${SUDO[@]}" rm -f "$DESTDIR$f"; done; }
user_rm() { local f; for f in "$@"; do rm -f "$USER_HOME/$f"; done; }
sys_run() { [[ -n $DESTDIR ]] || "${SUDO[@]}" "$@" || true; }
user_run() { [[ -n $DESTDIR ]] || "$@" || true; }

remove_fn-lock() {
  user_run systemctl --user disable --now fnlock-osd.service
  sys_run systemctl disable --now fnlock-watch.service
  user_rm .local/bin/fnlock-osd .config/systemd/user/fnlock-osd.service
  sys_rm /usr/local/bin/fnlock-watch /etc/systemd/system/fnlock-watch.service
  sys_run systemctl daemon-reload
}

remove_camera-key() {
  user_run systemctl --user disable --now camera-privacy-osd.service
  sys_run systemctl disable --now camera-privacy-watch.service
  user_rm .local/bin/camera-privacy-osd .config/systemd/user/camera-privacy-osd.service
  sys_rm /usr/local/bin/camera-privacy-watch /etc/systemd/system/camera-privacy-watch.service
  sys_run systemctl daemon-reload
}

remove_wake-boost() {
  sys_rm /usr/lib/systemd/system-sleep/lpmd-wake-boost
}

remove_ambient-sensor() {
  sys_run systemctl disable --now zenbook-ambient-sensor.service
  sys_rm /usr/local/libexec/zenbook-ambient-sensor-init /etc/systemd/system/zenbook-ambient-sensor.service
  sys_run systemctl daemon-reload
}

remove_webcam-tuning() {
  sys_rm /etc/udev/rules.d/99-asus-webcam.rules
  sys_run udevadm control --reload
}

remove_npu-access() {
  sys_rm /etc/udev/rules.d/71-intel-npu-uaccess.rules
  sys_run udevadm control --reload
}

remove_keyboard-idle() {
  user_rm .config/hypr/keyboard-backlight-idle.qml
  echo "  keyboard-idle: also remove its launch_on_start line from ~/.config/hypr/autostart.lua"
}

remove_speaker-tuning() {
  user_rm .config/pipewire/pipewire.conf.d/zenbook-speaker-fx.conf
  echo "  speaker-tuning: run 'systemctl --user restart pipewire'; your impulse response stays in ~/.local/share/pipewire-fx"
}

remove_icc-profile() {
  echo "  icc-profile: remove the icc setting from ~/.config/hypr/monitors.lua, then delete the file in ~/.local/share/icc"
}

if [[ -z $DESTDIR && $EUID -eq 0 ]]; then
  echo "Run this as your normal user, not root. It uses sudo where needed." >&2
  exit 1
fi

components=("$@")
(( ${#components[@]} )) || components=("${ALL[@]}")

for component in "${components[@]}"; do
  if ! declare -F "remove_$component" >/dev/null; then
    echo "Unknown component: $component" >&2
    exit 1
  fi
  echo "Removing $component"
  "remove_$component"
done
echo "Done."
