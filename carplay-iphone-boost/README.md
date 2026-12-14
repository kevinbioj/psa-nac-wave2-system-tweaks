# carplay-iphone-boost

**Target:** NAC Wave 2, firmware `21.08.90.52`. **Status:** ❌ **DO NOT USE: makes the
NAC crash and reboot on about one boot out of two.** Confirmed on a real car:
removing the rule (`revert.sh`) fixes it.

Suspected cause: the rule fires during udev coldplug, very early in boot. It then
starts the CarPlay daemon (`oip-pi-dipo`, `WatchdogSec=10`,
`OnFailure=recovery@…:5`) before the HMI is up. If the daemon misses its watchdog,
the firmware's recovery system can restart the whole unit. Evidence would show up as
`RECOVER:` lines in `/var/lib/systemd/system_status.txt`.

When an iPhone is connected while the NAC is booting, this mod tells the head
unit to bring CarPlay up first. It covers both cases: the phone was left plugged in, or
you plug it in right after starting the car.

## The problem

The NAC has a boot-time priority system, the "last user context" (LUC). If a USB
device is plugged in during boot, a udev rule (`/etc/udev/rules.d/60-usb-trigger-luc.rules`)
is meant to give the media services priority. That rule has two bugs:

1. Its very first line, `KERNEL!="sd[a-z]"`, sends everything that isn't a USB stick
   straight to the end. The Apple section further down **never runs**.
2. Its list of Apple product IDs stops at `12a6`/`12aa`. Modern iPhones report
   `05ac:12a8`, so they wouldn't match even if that section ran.

Even with both bugs fixed, that rule would only boost the **media** app, not CarPlay.

## The fix

`apply.sh` adds **one new rule file**. Continental's files are left untouched.

```
ACTION!="add", GOTO="nac_mods_cp_boost_end"
TEST=="/run/luc_startup_finished", GOTO="nac_mods_cp_boost_end"
SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="05ac", ATTR{idProduct}=="12[0-9a-f][0-9a-f]", RUN+="/usr/bin/systemctl --no-block start luc@sk-boost-carplay.service"
LABEL="nac_mods_cp_boost_end"
```

(Same `TEST==` / `GOTO` syntax as the stock rule, so this udev version is known to accept it.)

- `05ac:12xx` covers every Apple iPhone, iPad and iPod.
- It only fires **during boot**. Once boot is done, the NAC's LUC manager creates
  `/run/luc_startup_finished` and stops taking requests.
- `luc@sk-boost-carplay` is the NAC's **own** CarPlay boost profile, the one the HMI
  uses (`/etc/systemd/system/cgroups/config/sk-boost-carplay`). It starts `usbmgr`,
  `mms`, `mms-device-monitor`, the CarPlay daemon `oip-pi-dipo` and the CarPlay app,
  then gives them CPU priority for 20 s. No new mechanism is introduced.

It works alongside [`carplay-boot-priority`](../carplay-boot-priority/), which moves
CarPlay up the boot order whether or not a phone is connected. This mod adds a CPU boost
and an immediate start when a phone *is* connected.

## Files touched

| File | Change | Backup |
|---|---|---|
| `/etc/udev/rules.d/61-nac-mods-carplay-iphone-boost.rules` | new file | none needed: `revert.sh` deletes it |

## Apply / revert

```sh
tools/nac run carplay-iphone-boost/apply.sh  && tools/nac reboot
tools/nac run carplay-iphone-boost/revert.sh && tools/nac reboot
```

## Checking it works

Boot with the iPhone plugged in, then:

```sh
tools/nac 'journalctl -b -u "luc@sk-boost-carplay.service" --no-pager | tail -5; \
  for s in oip-pi-dipo ovip-sys-conn-carplayapplication; do printf "%-34s %s\n" $s "$(systemctl show -p ActiveEnterTimestampMonotonic $s.service | cut -d= -f2)"; done'
```

The `luc@sk-boost-carplay` unit should show `Setting LUC for sk-boost-carplay`. The
CarPlay daemon and app should then be up earlier than without the mod (values are µs
since boot).

## Side effects

- CarPlay starts early even if CarPlay is turned off on the phone, or the device
  doesn't support it. That costs nothing more: those services start during boot anyway.
- During those 20 s, the other boot services get a little less CPU. If you press a
  key that triggers another boost in the meantime, it replaces this one, which is the
  NAC's normal behaviour.
