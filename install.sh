#!/bin/bash
# Installs fixes for the ASUS Zenbook S14 (UX5406AA) on Omarchy / Arch Linux.
#
#   ./install.sh                 install every default component
#   ./install.sh fn-lock wake-boost
#   ./install.sh --list
#   IR=/path/to/impulse.wav ./install.sh speaker-tuning
#   ICC=/path/to/profile.icm ./install.sh icc-profile
#
# Run it as your normal user. It asks for sudo when a component needs root.
set -euo pipefail

HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
DEFAULT=(fn-lock camera-key wake-boost ambient-sensor webcam-tuning npu-access keyboard-idle)
OPTIONAL=(speaker-tuning icc-profile)

# DESTDIR stages everything under a directory and skips systemctl, udevadm and
# sudo. It is for testing the installer, not for real installs.
DESTDIR=${DESTDIR:-}
if [[ -n $DESTDIR ]]; then
  SUDO=()
  USER_HOME="$DESTDIR/home"
else
  SUDO=(sudo)
  USER_HOME="$HOME"
fi

sys_file() { "${SUDO[@]}" install -Dm"$1" "$2" "$DESTDIR$3"; }
user_file() { install -Dm"$1" "$2" "$USER_HOME/$3"; }
sys_run() { [[ -n $DESTDIR ]] || "${SUDO[@]}" "$@"; }
user_run() { [[ -n $DESTDIR ]] || "$@"; }
need() {
  local missing=()
  for cmd in "$@"; do command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd"); done
  if (( ${#missing[@]} )); then
    echo "  warning: not found: ${missing[*]} (see Requirements in the README)" >&2
  fi
}

install_fn-lock() {
  need inotifywait
  sys_file 755 "$HERE/fn-lock/fnlock-watch" /usr/local/bin/fnlock-watch
  sys_file 644 "$HERE/fn-lock/fnlock-watch.service" /etc/systemd/system/fnlock-watch.service
  user_file 755 "$HERE/fn-lock/fnlock-osd" .local/bin/fnlock-osd
  user_file 644 "$HERE/fn-lock/fnlock-osd.service" .config/systemd/user/fnlock-osd.service
  sys_run systemctl daemon-reload
  sys_run systemctl enable --now fnlock-watch.service
  user_run systemctl --user daemon-reload
  user_run systemctl --user enable --now fnlock-osd.service
}

install_camera-key() {
  need inotifywait python3
  sys_file 755 "$HERE/camera-key/camera-privacy-watch" /usr/local/bin/camera-privacy-watch
  sys_file 644 "$HERE/camera-key/camera-privacy-watch.service" /etc/systemd/system/camera-privacy-watch.service
  user_file 755 "$HERE/camera-key/camera-privacy-osd" .local/bin/camera-privacy-osd
  user_file 644 "$HERE/camera-key/camera-privacy-osd.service" .config/systemd/user/camera-privacy-osd.service
  sys_run systemctl daemon-reload
  sys_run systemctl enable --now camera-privacy-watch.service
  user_run systemctl --user daemon-reload
  user_run systemctl --user enable --now camera-privacy-osd.service
}

install_wake-boost() {
  need intel_lpmd_control
  sys_file 755 "$HERE/wake-boost/lpmd-wake-boost" /usr/lib/systemd/system-sleep/lpmd-wake-boost
}

install_ambient-sensor() {
  need python3
  sys_file 755 "$HERE/ambient-sensor/zenbook-ambient-sensor-init" /usr/local/libexec/zenbook-ambient-sensor-init
  sys_file 644 "$HERE/ambient-sensor/zenbook-ambient-sensor.service" /etc/systemd/system/zenbook-ambient-sensor.service
  sys_run systemctl daemon-reload
  sys_run systemctl enable --now zenbook-ambient-sensor.service
}

install_webcam-tuning() {
  need v4l2-ctl
  sys_file 644 "$HERE/webcam-tuning/99-asus-webcam.rules" /etc/udev/rules.d/99-asus-webcam.rules
  sys_run udevadm control --reload
  sys_run udevadm trigger --subsystem-match=video4linux --action=add
}

install_npu-access() {
  sys_file 644 "$HERE/npu-access/71-intel-npu-uaccess.rules" /etc/udev/rules.d/71-intel-npu-uaccess.rules
  sys_run udevadm control --reload
  sys_run udevadm trigger --subsystem-match=accel --action=add
}

install_keyboard-idle() {
  need quickshell brightnessctl
  user_file 644 "$HERE/keyboard-idle/keyboard-backlight-idle.qml" .config/hypr/keyboard-backlight-idle.qml
  cat <<'NOTE'
  keyboard-idle: add this line to ~/.config/hypr/autostart.lua, then log out and in:
    o.launch_on_start([[quickshell -n -p "$HOME/.config/hypr/keyboard-backlight-idle.qml"]])
NOTE
}

install_speaker-tuning() {
  local ir=${IR:-}
  if [[ -z $ir || ! -f $ir ]]; then
    echo "  speaker-tuning needs a stereo impulse response: IR=/path/to/file.wav $0 speaker-tuning" >&2
    return 1
  fi
  need pipewire
  if [[ ! -e /usr/lib/lv2/lsp-plugins.lv2 ]]; then
    echo "  warning: lsp-plugins-lv2 not found; the limiter needs it" >&2
  fi
  local ir_dest=".local/share/pipewire-fx/$(basename -- "$ir")"
  user_file 644 "$ir" "$ir_dest"
  local conf="$USER_HOME/.config/pipewire/pipewire.conf.d/zenbook-speaker-fx.conf"
  mkdir -p "$(dirname "$conf")"
  # The real home path goes in the config even when staging under DESTDIR.
  sed "s|@IR_FILE@|$HOME/$ir_dest|g" "$HERE/speaker-tuning/zenbook-speaker-fx.conf.in" >"$conf"
  echo "  speaker-tuning: run 'systemctl --user restart pipewire' to switch it on (audio stops for a moment)"
}

install_icc-profile() {
  local icc=${ICC:-}
  if [[ -z $icc || ! -f $icc ]]; then
    echo "  icc-profile needs the profile file: ICC=/path/to/profile.icm $0 icc-profile" >&2
    echo "  See icc-profile/README.md for where to get it." >&2
    return 1
  fi
  local name
  name=$(basename -- "$icc")
  user_file 644 "$icc" ".local/share/icc/$name"
  cat <<NOTE
  icc-profile: add this to the laptop panel's rule in ~/.config/hypr/monitors.lua:
    supports_hdr = -1, icc = "$HOME/.local/share/icc/$name"
NOTE
}

if [[ ${1:-} == --list ]]; then
  printf 'default:  %s\n' "${DEFAULT[*]}"
  printf 'optional: %s\n' "${OPTIONAL[*]}"
  exit 0
fi

if [[ -z $DESTDIR && $EUID -eq 0 ]]; then
  echo "Run this as your normal user, not root. It uses sudo where needed." >&2
  exit 1
fi

model=$(cat /sys/class/dmi/id/product_name 2>/dev/null || true)
if [[ $model != *UX5406* ]]; then
  echo "warning: this machine reports '${model:-unknown}', not a Zenbook S14 UX5406." >&2
  echo "         These fixes were only tested on the UX5406AA." >&2
fi

components=("$@")
(( ${#components[@]} )) || components=("${DEFAULT[@]}")

for component in "${components[@]}"; do
  if ! declare -F "install_$component" >/dev/null; then
    echo "Unknown component: $component (try --list)" >&2
    exit 1
  fi
  echo "Installing $component"
  "install_$component"
done
echo "Done."
