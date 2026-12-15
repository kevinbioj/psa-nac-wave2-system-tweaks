# carplay-boot-priority

**Target:** NAC Wave 2, firmware `21.08.90.52`. **Status:** ❌ **DO NOT USE.** Confirmed on
2026-12-15 to cause boot loops: after a software `reboot` the NAC restarts over and over,
and after a cold start (ignition) it loops once before booting. Removing the mod fixes it.
It was probably also behind the crashes first blamed on `carplay-iphone-boost`.

Starts CarPlay earlier when the head unit boots. The case it helps most: you start the
car with the iPhone already plugged in, or you plug it in straight away.

## The problem

During boot, `/etc/systemd/system/cgroups/staged-boot.sh` starts the HMI apps
**one at a time**. It waits for each one to finish starting before moving on to the
next. CarPlay comes **12th**:

```
navapp → radio → media → iptables → firewall → speech → phone → internet
→ settings → bluetooth → addressbook → CarPlay → Android Auto → MirrorLink
```

Starting the CarPlay app also starts the CarPlay daemon (`oip-pi-dipo`, binary
`conn_DigitalIPodOut`). Meanwhile the media server, which detects the iPhone, is set up
to **wait for the CarPlay service** before it opens CarPlay on the phone (registry key
`ERG_OIP_MMS_IPOD_CARPLAY_START_DEPENDENCY = wait`). So an iPhone plugged in during
boot has to wait until the 11 apps ahead of CarPlay have started.

## The fix

`apply.sh` moves the single `start_service ovip-sys-conn-carplayapplication.service`
line so that it runs right after `iptables` and `oip-pi-dynamicfirewall`. The
CarPlay daemon requires both. Nothing is added or removed; only the order changes:

```
navapp → radio → media → iptables → firewall → CarPlay → speech → phone → …
```

The other apps (voice, phone, internet, settings, Bluetooth, contacts) therefore start
a little later. The script checks the file has exactly the expected lines, and stops
without changing anything otherwise.

## Files touched

| File | Change | Backup |
|---|---|---|
| `/etc/systemd/system/cgroups/staged-boot.sh` | CarPlay line moved up | `staged-boot.sh.orig` |

(`/lib/systemd/system` is a symlink to `/etc/systemd/system` on this firmware.)

## Apply / revert

```sh
tools/nac run old/carplay-boot-priority/apply.sh  && tools/nac reboot
tools/nac run old/carplay-boot-priority/revert.sh && tools/nac reboot
```

## Measuring it

Run this right after a boot, once with the mod and once without:

```sh
tools/nac 'for s in mms oip-pi-dipo ovip-sys-conn-carplayapplication ovip-sys-start-fullUserMode; do printf "%-36s %s\n" $s "$(systemctl show -p ActiveEnterTimestampMonotonic $s.service | cut -d= -f2)"; done'
```

The values are µs since boot. `oip-pi-dipo` should be ready noticeably earlier with the
mod.

**Measure with another app on screen at shutdown, not CarPlay.** If CarPlay was the
last app displayed when the car was turned off, the NAC's "last user context" already
starts CarPlay early with a CPU boost. In that case this mod changes nothing, and
turning the car off on the CarPlay screen is a free way to get the same result.
