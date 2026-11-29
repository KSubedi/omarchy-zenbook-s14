# Display colour profile

The Zenbook S14's OLED panel (Samsung ATNA40HQ05-0) has a wide gamut. Without
a colour profile, ordinary sRGB content looks oversaturated. ASUS ships a
factory profile for the panel with Windows, and Hyprland can use it.

The profile itself is not in this repository. Its copyright tag reads
"(C) ASUSTeK COMPUTER INC. All rights reserved", so it is not mine to
redistribute. You can copy it from the laptop's own Windows install.

## Get the profile

On Windows, colour profiles are kept in
`C:\Windows\System32\spool\drivers\color\`. For this panel the files are:

| File | Use |
|---|---|
| `UX5406AA_8086_834C422A.icm` | The normal (SDR) profile. This is the one to use. |
| `UX5406AA_8086_834C422A_HDR.icm` | For Windows HDR mode. Not needed here. |
| `UX5406AA_8086_834C422A_CMDEF.icm` | The colour-management default. Not needed here. |

The name follows the panel (`422A` is the Samsung panel's product code), so a
unit with a different panel will have a differently named file. Copy the file
to a USB stick, or mount the Windows partition from Linux if you dual boot.

## Install it

```bash
ICC=/path/to/UX5406AA_8086_834C422A.icm ./install.sh icc-profile
```

This copies the profile to `~/.local/share/icc/` and prints the monitor rule
to use. In `~/.config/hypr/monitors.lua`, add `icc` to the laptop panel's
rule, for example:

```lua
hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 2,
  supports_hdr = -1, icc = "/home/YOU/.local/share/icc/UX5406AA_8086_834C422A.icm" })
```

Use the full path; keep your own `position` and `scale`. Hyprland applies it
when the config reloads.

## Notes

- With `icc` set, Hyprland ignores the rule's `cm` and luminance settings, so
  this is an SDR setup. `supports_hdr = -1` stops Hyprland from switching the
  panel to HDR.
- I tried always-on HDR on this panel and went back to SDR with this profile:
  in HDR mode purples drifted slightly toward blue, and Chromium-based browsers
  drew at a fixed brightness that ignored the SDR brightness setting.
- External monitors are not affected; the profile is set per output.
