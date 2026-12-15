# logging-reduction

**Target:** NAC Wave 2, firmware `21.08.90.52`. **Status:** ✅ tested: applies
cleanly with no side effects. **No speed-up you can feel** in daily use.

Two background logging jobs run all the time on the stock firmware. This mod turns
them down.

## Changes

**A. Media server (MMS) verbosity: `debug` → `warn`** (`/etc/mms.conf`, and
`/var/lib/mms/mms.conf` when it exists)
The media server logs at debug level during every playback and library sync.
Static analysis of `libcas-mms-plugin.so` shows that MMS tries
`/var/lib/mms/mms.conf` **before** `/etc/mms.conf`, and that its built-in default
level appears to be `debug`. This hasn't been confirmed on a running unit. If the
`/var` copy exists, editing only `/etc/mms.conf` may therefore have no effect.
`apply.sh` updates both files and adds the line where it's missing.
(`verbose_level` has no registry key, so the config file is the only source.)

**B. DLT offline trace off, daemon log level 6 → 3** (`/etc/dlt.conf`)
With `OfflineTraceDirectory` set, the DLT daemon keeps writing *every*
application's trace to `/tmp/dltoffline`, which lives in RAM. This mod comments that
line out. `LoggingLevel` only affects the daemon's own messages; it is lowered as
well.

## Files touched

| File | Change | Backup |
|---|---|---|
| `/etc/mms.conf` | `verbose_level=debug` → `warn` | `/etc/mms.conf.orig` |
| `/var/lib/mms/mms.conf` (if present) | `verbose_level` set to `warn` (added if missing) | `/var/lib/mms/mms.conf.orig` |
| `/etc/dlt.conf` | `OfflineTraceDirectory` commented out, `LoggingLevel = 3` | `/etc/dlt.conf.orig` |

## Apply / revert

```sh
tools/nac run old/logging-reduction/apply.sh  && tools/nac reboot
tools/nac run old/logging-reduction/revert.sh && tools/nac reboot
```

## What to expect

This mod removes a constant CPU and RAM-write load. It does not make the hardware
any faster. Most of the NAC's sluggishness comes from its i.MX6-class SoC, Qt 5.2 QML
screens, the media SQLite database and navigation, and this mod changes none of
those. In testing, nothing broke and the UI didn't feel any faster. That test was
run with an earlier version that only edited `/etc/mms.conf`. It's best seen
as freeing a little headroom, not as a speed boost.

## Investigated and dropped: QML disk cache

This firmware ships **Qt 5.2.1**. Qt only gained the QML disk cache
(`QML_DISK_CACHE_PATH`, `.qmlc` files) in 5.8/5.9. Also, the HMI screens are
compiled into the `libUniversePlugin_*` libraries. Setting those environment
variables would therefore be silently ignored, so this mod doesn't use them.
