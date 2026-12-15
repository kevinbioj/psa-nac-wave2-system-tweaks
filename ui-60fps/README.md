# ui-60fps

**Target:** NAC Wave 2, firmware `21.08.90.52`. **Status:** ✅ tested on a car: installed
for good, and the UI is visibly smoother.

Runs the HMI at **60 fps instead of 30 fps**: menus, scrolling, animations and
screen transitions.

## The problem

The Wayland compositor's frame rate is set by `/usr/bin/ovip-sys-framerate-reduction.sh`,
through `xs-output-control -o 0 -i <interval>`. 60 Hz is divided by the interval:

| Situation | Stock | With this mod |
|---|---|---|
| Normal use | interval 2 → **30 fps** | interval 1 → **60 fps** |
| Start-up | 30 fps | 30 fps (unchanged) |
| Reversing camera | 30 fps | 30 fps (unchanged) |
| Voice recognition | 10 fps | 10 fps (unchanged) |

Interval 1 is never used on stock firmware. When start-up ends, `default-cgroup.sh`
calls `ovip-sys-framerate-reduction.sh system-startup end`, which settles on the
30 fps default for the rest of the drive.

## The fix

`apply.sh` changes **one line**: the default in `calculate_refresh_interval`
goes from `newFramerate="2"` to `newFramerate="1"`. Every caller (parking aid / reversing
camera, voice recognition, start-up) already goes through this script, so all their
reductions keep working.

The change takes effect **immediately** and persists across restarts. The full power
cycle below is still **mandatory** after applying or reverting.

> ⚠️ **Then restart the NAC properly (mandatory):** turn the ignition off, wait until
> the NAC is fully off (the ESP32's LEDs must be off), then turn the ignition back on.
> **Never force a reboot** (`reboot`, `tools/nac reboot`): it can send the NAC into a
> boot loop.

## Files touched

| File | Change | Backup |
|---|---|---|
| `/usr/bin/ovip-sys-framerate-reduction.sh` | default interval 2 → 1 | `ovip-sys-framerate-reduction.sh.orig` |

## Apply / revert

```sh
tools/nac run ui-60fps/apply.sh
tools/nac run ui-60fps/revert.sh
```

To try it without installing anything (resets at the next boot):

```sh
tools/nac 'XDG_RUNTIME_DIR=/tmp xs-output-control -o 0 -i 1'   # 60 fps
tools/nac 'XDG_RUNTIME_DIR=/tmp xs-output-control -o 0 -i 2'   # back to 30
```

## Cost

Twice as many frames means more work for the GPU and the compositor. Continental may
have capped it at 30 to leave headroom for the i.MX6. To see the cost on your unit,
compare `tools/collect-metrics carplay` with and without the mod: look at the CPU
used by `wayland-viv-compositor` and the HMI processes, and at the temperature. If
navigation or CarPlay become slower, revert.
