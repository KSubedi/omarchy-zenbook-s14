# Zenbook S14 on Omarchy

Small fixes that make an ASUS Zenbook S14 (UX5406AA) behave on
[Omarchy](https://omarchy.org) and other Arch-based setups: an on-screen
display for Fn lock, a camera privacy key that works, fast wake from sleep, a
light sensor that always shows up, a better webcam picture, and speaker tuning.

Each fix is a separate component. Install all of them or only the ones you
need.

| Component | Problem on this laptop | What it does |
|---|---|---|
| [`fn-lock`](#fn-lock) | Fn+Esc toggles Fn lock with no feedback and no way to read the state | Tracks the state and shows an OSD |
| [`camera-key`](#camera-key) | The camera key does nothing visible: no light, camera not blanked | Makes the key apply, and shows an OSD |
| [`wake-boost`](#wake-boost) | The first 10 seconds after wake are sluggish | Keeps all CPU cores available across sleep and for 25 s after wake |
| [`ambient-sensor`](#ambient-sensor) | The ambient-light sensor can be missing after boot | Rebinds the sensor hub at boot until the sensor appears |
| [`webcam-tuning`](#webcam-tuning) | The webcam picture is flat and washed out | Applies better picture settings whenever the camera appears |
| [`npu-access`](#npu-access) | The Intel NPU is not usable by a normal user | Gives the logged-in user access |
| [`keyboard-idle`](#keyboard-idle) | The keyboard backlight stays on while you read or watch | Turns it off after 10 s idle and restores it on activity |
| [`speaker-tuning`](#speaker-tuning) (optional) | The speakers sound thin | A PipeWire filter on the speaker output only |
| [`icc-profile`](#icc-profile) (optional) | Colours on the OLED look oversaturated | Sets up ASUS's factory colour profile in Hyprland |

Tested on one machine: UX5406AA, BIOS 310, Intel Core Ultra 9 386H, Omarchy
4.6 (rc), kernel 7.3.6, Hyprland 0.57. See
[docs/hardware-notes.md](docs/hardware-notes.md) for what else I learned about
this laptop on Linux, including things that are not fixed here.

## Install

```bash
git clone https://github.com/KSubedi/omarchy-zenbook-s14.git
cd omarchy-zenbook-s14
./install.sh                       # every default component
./install.sh fn-lock camera-key    # or only some
./install.sh --list
```

Run it as your normal user. It asks for sudo when a component installs system
files. Read the scripts first: several run as root.

To remove everything, or one component:

```bash
./uninstall.sh
./uninstall.sh wake-boost
```

### Requirements

```bash
sudo pacman -S --needed inotify-tools python v4l-utils brightnessctl
```

- `wake-boost` only matters if `intel_lpmd` is installed and running (Omarchy
  installs it on this hardware).
- `keyboard-idle` needs `quickshell` and Hyprland, both part of Omarchy.
- `speaker-tuning` needs `lsp-plugins-lv2` and an impulse response file.
- The OSDs use `omarchy osd`. Without Omarchy they fall back to `notify-send`.

## Components

### fn-lock

![Fn lock OSD](screenshots/fn-lock-osd.png)

Fn+Esc switches the top row between F1–F12 and media keys. The kernel's
`asus-wmi` driver handles the key itself, sends no key event, and the firmware
always reports the same value when asked for the state. So nothing on the
desktop can tell which mode you are in.

`fnlock-watch` (root service) sets a kprobe on `wmi_evaluate_method` and
filters for the firmware call that sets Fn lock. It writes `1` (F1–F12) or `0`
(media keys) to `/run/fnlock/state`. `fnlock-osd` (user service) watches that
file and shows the OSD. Other tools can read the file too.

If it stops working after a kernel update, check
`journalctl -u fnlock-watch`. The kprobe depends on the argument layout of
`wmi_evaluate_method` on x86-64.

### camera-key

![Camera key OSD](screenshots/camera-key-osd.png)

The camera key toggles a firmware privacy mode: the key light turns red and
the camera sends a crossed-out image. On kernel 7.3 the press only takes
effect once the OS reads one particular firmware value, and the kernel does
not read it. The result is a key that seems dead, or a camera that is blanked
with no light to tell you why.

`camera-privacy-watch` (root service) listens for the key and does that read
through the `asus-nb-wmi` debugfs interface, then writes `on` (privacy on,
camera blanked) or `off` to `/run/camera-privacy/state`.
`camera-privacy-osd` (user service) shows the OSD.

If face unlock with Howdy suddenly fails, check this first: with privacy on,
the infrared camera sends flat grey frames.

Once a kernel carries the upstream `asus-wmi` fix for this key, the extra read
is harmless and the OSD still works.

### wake-boost

`intel_lpmd` saves power by confining apps to the four low-power cores when
the machine looks idle. A machine that has just woken looks idle, so the burst
of work at wake (lock screen, face unlock, browser catching up) ran on those
cores at about 1.3 GHz. Here that meant roughly 12 seconds of lag and a face
scan that took 4 to 6 seconds in place of 1.4.

`lpmd-wake-boost` is a systemd sleep hook. It switches `intel_lpmd` off before
sleep and hands control back 25 seconds after wake. On 45-second test sleeps,
wake to unlocked took 2.2 seconds with no time spent confined. It does nothing
if `intel_lpmd` is not running.

The hook is installed in `/usr/lib/systemd/system-sleep/`. On this system,
hooks in `/etc/systemd/system-sleep/` were not run.

### ambient-sensor

The ambient-light sensor sits behind the Intel Integrated Sensor Hub and can
be absent after boot. `zenbook-ambient-sensor-init` runs once at boot: if no
illuminance device exists, it rebinds the sensor hub's PCI device
(`0000:00:12.0`) and waits up to 30 seconds for the sensor.

This only makes the sensor available at
`/sys/bus/iio/devices/iio:device*/in_illuminance_raw`. It does not change
brightness on its own.

### webcam-tuning

A udev rule for the built-in FHD webcam (USB `3277:0059`). It sets brightness,
contrast, saturation, gamma, sharpness and backlight compensation each time
the camera appears, and adds a stable `/dev/asus-webcam` symlink. The values
are to my taste; edit the rule to change them.

### npu-access

The Intel NPU driver package limits the device to the `render` group. This
udev rule tags it `uaccess`, so whoever is logged in at the laptop can use it
(for OpenVINO and similar) without group changes.

### keyboard-idle

A small Quickshell script that turns the keyboard backlight off after 10
seconds without input and restores the previous level on the next key press or
touch. The installer copies it to `~/.config/hypr/` and prints the line to add
to `~/.config/hypr/autostart.lua`.

### speaker-tuning

Optional, and not installed by default. A PipeWire filter chain that sits in
front of the built-in speakers only; headphones, HDMI and USB audio are left
alone. The chain is: convolver, 60 Hz high-pass, a +3 dB bell at 766 Hz, and
a limiter at -1 dB.

The convolver needs a stereo impulse response (a 48 kHz `.wav` file), which is
not included here. Mine is a Dolby "Music, Balanced" response that came with
an Easy Effects speaker preset; it is Dolby's, not mine to redistribute.
Collections of such responses for laptop speakers exist, for example
[linux-thinkpad-speaker-improvements](https://github.com/shuhaowu/linux-thinkpad-speaker-improvements)
and the [Easy Effects community presets](https://github.com/wwmm/easyeffects/wiki/Community-presets).
Those are in `.irs` format, which is a WAV file under another name. None of
them was made for this laptop, so judge by ear. The rest of the chain was
tuned by ear on the S14 with the Balanced response.

```bash
sudo pacman -S --needed lsp-plugins-lv2
IR=/path/to/impulse-response.wav ./install.sh speaker-tuning
systemctl --user restart pipewire
```

The filter targets the sink named
`alsa_output.pci-0000_00_1f.3-platform-sof_sdw.HiFi__Speaker__sink`. Check
yours with `pactl list short sinks` and edit the config if it differs.

### icc-profile

Optional, and not installed by default. The OLED panel is wide-gamut, and
ASUS's factory colour profile makes ordinary content look right in Hyprland.
The profile is ASUS's copyrighted file, so it is not included: copy it from
the laptop's Windows install. [icc-profile/README.md](icc-profile/README.md)
says where to find it and how to set it up.

```bash
ICC=/path/to/UX5406AA_8086_834C422A.icm ./install.sh icc-profile
```

## Contributing

Reports from other Zenbook S14 units and BIOS versions are especially useful.
See [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

[MIT](LICENSE). An independent project, not affiliated with ASUS, Intel, or
Omarchy.
