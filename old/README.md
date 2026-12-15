# old: retired mods

> **Do not install these.** Every mod in this folder is either **useless** (no
> difference you can notice) or **harmful** (breaks the head unit). They are kept only
> as a record of what was tried, and so their `revert.sh` stays at hand for a unit
> that still has one installed.

All results are from one car on firmware `21.08.90.52`.

| Mod | Goal | Verdict | Why |
|---|---|---|---|
| [`carplay-boot-priority/`](carplay-boot-priority/) | Start CarPlay 6th in the boot order instead of 12th | ☠️ **Harmful** | Boot loops (confirmed 2026-12-15): after a software `reboot` the NAC restarts over and over; after a cold start it loops once before booting. Removing it fixes it |
| [`carplay-fast-start/`](carplay-fast-start/) | Remove a fixed 20 s `sleep` from `atb_up.sh` at boot | 💤 Useless | No effect on CarPlay: the script sets up the telematics box (ATB2) USB link, not CarPlay's. The first "faster" result came from the LUC boot bias |
| [`logging-reduction/`](logging-reduction/) | Lower media-server logging, stop continuous DLT trace files in RAM | 💤 Useless | Applies cleanly, no side effects, but no speed-up you can feel |
| [`service-trim/`](service-trim/) | Stop 3 background services that only log diagnostics | 💤 Useless | Applies cleanly, no side effects, but no speed-up you can feel |

## Still installed on your NAC?

`tools/collect-metrics` shows which mods are on the unit (section "state of each
nac-mods mod" of the report). When in doubt, just run the `revert.sh` of each mod
below: it restores the original files, deletes the backups and temp files the mod left
behind, and does nothing if the mod isn't there.

```sh
export NAC_IP=192.168.1.42
tools/nac run old/carplay-boot-priority/revert.sh
tools/nac run old/carplay-fast-start/revert.sh
tools/nac run old/logging-reduction/revert.sh
tools/nac run old/service-trim/revert.sh
```

> ⚠️ **Then restart the NAC properly (mandatory):** turn the ignition off, wait until
> the NAC is fully off (the ESP32's LEDs must be off), then turn the ignition back on.
> **Never force a reboot** (`reboot`, `tools/nac reboot`): it can send the NAC into a
> boot loop.
