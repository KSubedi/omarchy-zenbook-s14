# Zenbook S14 (UX5406AA) hardware notes

Things learned while setting this laptop up, from one unit: BIOS
UX5406AA.310, Intel Core Ultra 9 386H, kernels 7.2.15 to 7.3.6. Treat them as
observations, not guarantees for other units or BIOS versions.

## Keys

- **Fn+Esc (Fn lock)** is handled inside `asus-wmi` (event `0x4e`) and emits no
  input event. Reading the state back with `DSTS(0x00100023)` always returns
  `0x10000`, so the only way to follow it is to watch the write,
  `DEVS(0x00100023, value)`: `1` is Fn lock on (F1–F12), `0` is media keys.
  The state at boot follows the module parameter `asus_wmi.fnlock_default`.
- **Camera key** sends `KEY_CAMERA` (212) on the "Asus WMI hotkeys" input
  device and toggles firmware camera privacy. The key light and the blanking
  only update when the OS reads `DSTS(0x00060078)`. Low bit `1` means the
  camera is available, `0` means privacy is on.
- Binding the camera key to anything that also disables the camera (for
  example de-authorising its USB device) is a mistake: the two states drift
  apart and the camera ends up either blanked or disconnected.

## Camera and face unlock

- The built-in webcam is USB `3277:0059`. The colour camera is `/dev/video0`
  and the infrared camera is `/dev/video2`.
- Howdy face unlock works with the infrared camera without
  `linux-enable-ir-emitter`. Enrolment failed with "all frames too dark" until
  `dark_threshold` in `/etc/howdy/config.ini` was raised from 50 to 90.
- With camera privacy on, the colour camera sends a crossed-out camera image
  and the infrared camera sends a few normal frames followed by flat grey.
  Howdy then fails every time. Check the key light before debugging anything
  else.

## Power and sleep

- Resume from sleep in the kernel is fast (about 0.2 s). Slow wake came from
  `intel_lpmd` confining user processes to the four low-power cores (CPUs
  12–15) right after wake. `cat /sys/fs/cgroup/user.slice/cpuset.cpus` shows
  the confinement; empty means all cores.
- The platform RAPL counter (`psys`) does not give a usable whole-system power
  figure on this machine. On battery it read several times the real draw (23 W
  against a measured 6.5 W at idle), and on AC it scaled differently again.
- The laptop does not report the USB-C adapter's voltage, so input power on AC
  cannot be measured. On battery, `BAT0/power_now` is accurate.
- Systemd sleep hooks placed in `/etc/systemd/system-sleep/` were not run on
  this system; `/usr/lib/systemd/system-sleep/` works.

## Audio

- The speakers are driven by four Cirrus CS35L56 amplifiers on SoundWire. On
  kernel 7.2.15 there were intermittent drop-outs, with SoundWire errors in
  the kernel log ("Bus clash", "Parity", "IO transfer timed out"): 42 bursts
  in 43 hours. Kernel 7.3.5 and later carry the Cirrus fix "ASoC: cs35l56:
  Wait for firmware timer expiry before system suspend", which is why this
  machine moved to a 7.3 kernel. I have not yet measured the error rate on
  7.3.6 over a comparable period.
- The speaker sink is
  `alsa_output.pci-0000_00_1f.3-platform-sof_sdw.HiFi__Speaker__sink`.

## Sensors and display

- The ambient-light sensor is behind the Intel Integrated Sensor Hub (PCI
  `0000:00:12.0`, driver `intel_ish_ipc`). In the dark it only reports a few
  discrete values (0.40, 0.79 and 1.17 lux) with occasional spikes, so
  anything that follows it needs smoothing and hysteresis at the low end.
- The panel is a Samsung OLED (ATNA40HQ05-0), with brightness through
  `intel_backlight`. See [icc-profile](../icc-profile/README.md) for colour. The keyboard
  backlight is `asus::kbd_backlight`.

## NPU

- The Intel NPU works with the `intel-npu-driver` package. Access is limited
  to the `render` group by default.
