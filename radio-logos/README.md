# radio-logos

**Target:** NAC Wave 2, firmware `21.08.90.52`. **Status:** ⚠️ not yet tested on a
car. The file layout was checked against the firmware, and the scripts were only
tested against a copy of the folder tree on a computer.

Adds logos for FM stations that show none, or replaces existing ones.

## How the NAC finds radio logos

- Logos: `/media/datastore/radio/stationLogos/<COUNTRY-ISO3>/<PI>.png`
  - 256×256 PNG, 8-bit RGB (no transparency)
  - file name = the station's **RDS PI code** (4 hex digits), e.g. `FRA/F210.png`
- Index: `/media/datastore/radio/stationLogos/PI_Code_List.csv`
  (`ID,CC,PI,Label`, CRLF line endings, IDs in sequence)
- `/media/datastore` is on the eMMC, mounted read-only. The firmware's own
  `/usr/bin/ovip-ssw-remount-eMMC.sh RORW|RWRO` switches it to read-write and back.

## 1. Prepare logos on your computer (macOS)

Nothing in this step touches the car. `add_radio_logo.sh` uses `sips`, which comes
with macOS.

```sh
cd radio-logos

# Get the factory CSV from the NAC
../tools/nac pull /media/datastore/radio/stationLogos/PI_Code_List.csv ./PI_Code_List.factory.csv

# Stage one logo per station: <country> <PI> <image> ["Label"]
./add_radio_logo.sh FR F210 ~/Downloads/nova.png "FR_F210_NOVA"
./add_radio_logo.sh DE D3AB ~/Downloads/ndr2.jpg

# Merge your additions into the factory CSV (IDs continue from the last one)
./merge_csv.sh ./PI_Code_List.factory.csv
```

The result is in `logo-staging/media/datastore/radio/stationLogos/`.

Tips:

- An RDS app on your phone or a site like fmscan.org gives you a station's PI code.
- Use a logo **without transparency**. Factory logos are plain RGB, so put
  transparent logos on a background first.

## 2. Copy the staged tree to the NAC

```sh
tar czf - -C logo-staging/media/datastore/radio stationLogos \
  | ../tools/nac 'rm -rf /tmp/stationLogos && tar xzf - -C /tmp'
```

## 3. Apply / revert

```sh
../tools/nac run apply.sh            # installs from /tmp/stationLogos (default)
../tools/nac run apply.sh /some/dir  # or from another folder on the NAC
../tools/nac reboot
```

`apply.sh` copies the staged files on top of the factory ones. It adds and
overwrites, but never deletes. The first time, it saves the whole factory folder to
`/media/datastore/radio/stationLogos.orig.tgz`. That backup is on the eMMC, so it
survives reboots. Before writing it, the script checks there is enough free space.

```sh
../tools/nac run revert.sh && ../tools/nac reboot
```

`revert.sh` puts the factory folder back exactly as it was. It extracts the backup
next to the current folder and only swaps it in once extraction has worked. The
backup itself is kept.

## Files touched

| Path | Change | Backup |
|---|---|---|
| `/media/datastore/radio/stationLogos/<CC>/<PI>.png` | added / replaced | `stationLogos.orig.tgz` |
| `/media/datastore/radio/stationLogos/PI_Code_List.csv` | replaced by merged CSV | `stationLogos.orig.tgz` |
