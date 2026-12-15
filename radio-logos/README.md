# radio-logos

**Target:** NAC Wave 2, firmware `21.08.90.52`. **Status:** ✅ tested on a car: works.

Adds logos for ~415 French stations that show none (FM PI codes and DAB+ SIds), and
replaces 88 outdated factory logos (ici, Europe 2, E1…).

## Contents

| Path | What it is |
|---|---|
| `assets/stationLogos/` | Ready-to-install tree: `FRA/<code>.png` (503 logos) + merged `PI_Code_List.csv` |
| `push_and_apply.sh` | Run on the Mac: sends `assets/stationLogos` to the NAC and runs `apply.sh` there |
| `apply.sh` | Run on the NAC: backs up the factory logos once, then copies the new ones on top |
| `revert.sh` | Run on the NAC: puts the factory logos back from the backup |

The logos come from
[smeukinou/AugmentedNacWave4](https://github.com/smeukinou/AugmentedNacWave4)
(`new_radio_icons/`, commit `e85f231`), converted to the Wave 2 format: 256×256 PNG,
8-bit RGB, no transparency, full tile like the factory logos. Codes with a dubious
logo (guessed from another station, website icon, photo) or a source under 96 px
were left out. The logos belong to their stations.

## How the NAC finds radio logos

- Logos: `/media/datastore/radio/stationLogos/<COUNTRY-ISO3>/<CODE>.png`, where the
  code is the station's **RDS PI** (FM) or **SId** (DAB+), 4 hex digits, e.g.
  `FRA/F210.png`.
- `RadioApp` (`CRadioLogoProvider`) reads
  `/media/datastore/radio/neighbourhoodLogos/<country>/…/<CODE>.png`. Those folders
  are symlinks to `stationLogos/<country>` for the current country (taken from the
  navigation) and its neighbours (FRA → BEL, CHE, DEU, ESP, GBR, ITA, LUX). The lookup
  is by file name only.
- Logos broadcast by the stations themselves (DAB+ slideshow) are never shown. The
  firmware has no path to display them.
- Index: `/media/datastore/radio/stationLogos/PI_Code_List.csv`. No program in the
  firmware reads it: we keep it up to date anyway (`ID,CC,PI,Label`, CRLF line
  endings, IDs in sequence).
- `/media/datastore` is on the eMMC, mounted read-only. The firmware's own
  `/usr/bin/ovip-ssw-remount-eMMC.sh RORW|RWRO` switches it to read-write and back.

## Install (from the Mac)

```sh
export NAC_IP=192.168.x.y
radio-logos/push_and_apply.sh
```

> ⚠️ **Then restart the NAC properly (mandatory):** turn the ignition off, wait until
> the NAC is fully off (the ESP32's LEDs must be off), then turn the ignition back on.
> **Never force a reboot** (`reboot`, `tools/nac reboot`): it can send the NAC into a
> boot loop.

`apply.sh` copies the files on top of the factory ones. It adds and overwrites, but
never deletes. The first time, it saves the whole factory folder to
`/media/datastore/radio/stationLogos.orig.tgz`. That backup is on the eMMC, so it
survives reboots. The script checks free space before the backup and before the copy
(the logos add about 15 MB).

## Revert

```sh
tools/nac run radio-logos/revert.sh
```

> ⚠️ **Then restart the NAC properly (mandatory):** turn the ignition off, wait until
> the NAC is fully off (the ESP32's LEDs must be off), then turn the ignition back on.
> **Never force a reboot** (`reboot`, `tools/nac reboot`): it can send the NAC into a
> boot loop.

`revert.sh` puts the factory folder back exactly as it was. It extracts the backup
next to the current folder and only swaps it in once extraction has worked. It then
deletes the backup (`stationLogos.orig.tgz`) and any leftover temp folder, so the
eMMC is back to its factory state. Running it again does nothing.

## Adding or changing a logo

Drop a 256×256 RGB PNG (no transparency) named after the code into
`assets/stationLogos/<COUNTRY-ISO3>/`, add its line at the end of
`assets/stationLogos/PI_Code_List.csv` (next ID, CRLF), then run `push_and_apply.sh`
again. An RDS app on your phone or a site like fmscan.org gives you a station's code.

## Files touched

| Path | Change | Backup |
|---|---|---|
| `/media/datastore/radio/stationLogos/<CC>/<CODE>.png` | added / replaced | `stationLogos.orig.tgz` |
| `/media/datastore/radio/stationLogos/PI_Code_List.csv` | replaced by merged CSV | `stationLogos.orig.tgz` |
