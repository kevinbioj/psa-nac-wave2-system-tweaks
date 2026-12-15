# service-trim

**Target:** NAC Wave 2, firmware `21.08.90.52`. **Status:** ✅ tested: applies
cleanly with no lost functions. **No speed-up you can feel** in daily use.

Stops and masks three background services whose only job is to produce diagnostic
logs (for DLT). They are checked not to provide any user feature, not to be
required by any other unit, and not to be watched by the watchdog.

| Service | What it does |
|---|---|
| `top.service` | runs `top -b` all the time (CPU), `Restart=always` |
| `topmem.service` | runs `top -b` all the time (memory) |
| `ovip-sys-diskfree-statistic.service` | loops `df`/`du` every 60 s |

Optional, commented out in `apply.sh`: `ovip-core-audio-pulse-monitor.service`
(records audio levels non-stop with `parecord`). It looks like a diagnostic, but
only enable it if you're sure no audio feature depends on it. `revert.sh` handles
it either way.

## How it masks on this old systemd

The firmware runs a ~2014 systemd (Linux 3.10):

- `systemctl --now` doesn't exist, so the script runs `stop` on its own.
- `systemctl mask` fails with *File exists* because the real unit files live in
  `/etc/systemd/system`. The script masks by hand instead: it moves the unit file
  to `<unit>.trim-bak` and puts a `/dev/null` symlink in its place.

## Files touched

| Path | Change | Backup |
|---|---|---|
| `/etc/systemd/system/<unit>` | replaced by a symlink to `/dev/null` | `/etc/systemd/system/<unit>.trim-bak` |

## Apply / revert

```sh
tools/nac run old/service-trim/apply.sh
tools/nac run old/service-trim/revert.sh
```

Takes effect right away and stays in place after a reboot.

## Do NOT trim

These look like good candidates but are not safe to touch:

- **Engineering mode** (`ovip-core-ssw-semdaemon`, `sem_hmi_mon`): watched by the
  watchdog and the recovery system, and other services depend on it. Masking it can
  leave the NAC stuck restarting in recovery mode.
- **Diagnostics** (`ovip-core-ssw-diag-*`, `*-rdbi`): dealer tools and coding
  need them.
- **Telematics / connectivity** (tbm, tsm, OnStar, eCall): safety and
  emergency features.
- Every **HMI application** (media, radio, phone, climate, drive, nav, …).

## What to expect

A small, steady drop in CPU use and in DLT traffic. It adds up with
`logging-reduction`, but in testing the UI didn't feel any faster.
