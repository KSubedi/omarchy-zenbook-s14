# Contributing

These fixes come from one laptop. The most useful contributions are reports
from other units.

## Reporting

Open an issue and include:

- the model and BIOS version: `cat /sys/class/dmi/id/product_name /sys/class/dmi/id/bios_version`
- kernel and distribution: `uname -r`, and `omarchy version` on Omarchy
- which component, what you expected, and what happened
- logs for the component, for example `journalctl -b -u fnlock-watch` or
  `journalctl -b -u camera-privacy-watch`

Check screenshots and logs for anything personal before posting.

If a kernel update makes a component unnecessary (the camera key fix landing
upstream, for example), say which kernel version, so the README can say so.

## Sending a change

1. Fork the repo and make a branch.
2. Keep each component independent: its own folder, its own entry in
   `install.sh` and `uninstall.sh`, its own section in the README.
3. Test on real hardware and say which model, BIOS and kernel you used.
   `DESTDIR=/tmp/stage ./install.sh` stages the files without touching the
   system, which is handy for checking the installer itself.
4. Scripts that run as root should do one small thing, fail safely, and do
   nothing on hardware they do not recognise.
5. No personal paths, usernames or hostnames. Use `%h` in user units and
   `$HOME` in scripts.
6. Do not add files you do not have the right to redistribute, such as
   vendor audio impulse responses or firmware.

New fixes for the same laptop family are welcome. Describe the problem first
in the pull request: what the laptop does wrong, how you confirmed the cause,
and how the fix was verified.

## Licence

By contributing you agree that your work is released under the MIT licence in
[LICENSE](LICENSE).
