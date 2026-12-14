# NAC Wave 2 mods

Small, reversible userspace mods for the **PSA / Stellantis NAC Wave 2**
infotainment head unit (Peugeot, Citroën, DS, Opel…).

> **Built and tested on NAC Wave 2, firmware `21.08.90.52` only.**
> Other firmware versions may use different files and paths. The scripts look
> for the exact lines they expect and stop without changing anything if they
> don't find them. Even so, read a mod's README before you run it on anything
> other than `21.08.90.52`.

## Mods

All results below are from one car on firmware `21.08.90.52`.

- **Works?** Does it install and run without breaking anything?
- **Useful?** Does it make a difference you can notice?

| Mod | Goal | Works? | Useful? |
|---|---|---|---|
| [`ui-60fps/`](ui-60fps/) | Run the interface at 60 fps instead of 30 fps (start-up, reversing camera and voice keep their stock limits) | ✅ Yes | ✅ **Yes**: the UI is visibly smoother |
| [`carplay-boot-priority/`](carplay-boot-priority/) | Start CarPlay 6th in the boot order instead of 12th (right after the firewall) | ✅ Yes, no side effects | 🟢 **Probably**: CarPlay feels faster to come up at boot (not measured yet) |
| [`carplay-fast-start/`](carplay-fast-start/) | Remove a fixed 20 s `sleep` from `atb_up.sh`, which runs at boot | ✅ Yes, no side effects | ❌ **No**: no effect on CarPlay start-up. The script sets up the telematics box (ATB2) USB link, not CarPlay's |
| [`logging-reduction/`](logging-reduction/) | Lower media-server logging and stop continuous DLT trace files in RAM | ✅ Yes, no side effects | ❌ **No**: no speed-up you can feel |
| [`service-trim/`](service-trim/) | Stop 3 background services that only log diagnostics (`top`, `topmem`, disk stats) | ✅ Yes, no side effects | ❌ **No**: no speed-up you can feel |
| [`radio-logos/`](radio-logos/) | Add or replace FM station logos (by RDS PI code) | ⚠️ Not tested on a car yet | Cosmetic only |
| [`carplay-iphone-boost/`](carplay-iphone-boost/) | Start CarPlay right away with a CPU boost when an iPhone is connected during boot | ❌ **No**: the NAC crashes and reboots on ~1 boot out of 2. **Do not use** | n/a |

Each mod lives in its own folder with:

- `apply.sh`: installs the mod. It backs up every file before changing it,
  and you can run it more than once safely.
- `revert.sh`: restores the backed-up originals.
- `README.md`: what the mod changes, why, and what to expect.

## Prerequisites

- **Root SSH access to the NAC.** See
  [open-my-nac](https://github.com/ludwig-v/open-my-nac) (ESP32-S3 USB exploit).
- A computer on the same network as the NAC (the NAC's Wi-Fi hotspot or your own).

## Running a mod

All `apply.sh` / `revert.sh` scripts run **on the head unit, as root**.
They are plain `/bin/sh` scripts and do not need any other file from their folder
(except `radio-logos`, which needs the logos you prepared). You can either copy them
to the NAC or stream them over SSH with the helper below. Streaming writes nothing
to the NAC's flash:

```sh
export NAC_IP=192.168.1.42            # your NAC's IP
tools/nac run carplay-fast-start/apply.sh
tools/nac run carplay-fast-start/revert.sh
```

Some mods only take effect after a reboot (`tools/nac reboot`). Each README says
whether yours does.

## Safety

- **Userspace only.** Nothing here touches the bootloader, kernel or partitions.
- Every change is backed up and can be reverted with `revert.sh`.
- The root filesystem is remounted read-write only while a script runs, then
  set back to read-only.
- Things deliberately **not** touched: safety and emergency services (eCall,
  telematics), dealer diagnostics and coding, the engineering-mode watchdog,
  and every HMI application.
- Still: this is your car. Keep a way to reach a root shell when something goes
  wrong, and don't experiment while driving.

## `tools/nac`: SSH helper

A small bash wrapper around `ssh`/`scp` for a rooted NAC. It sets up an old-OpenSSH
compatibility mode and keeps NAC host keys in a separate file.

```sh
export NAC_IP=192.168.1.42
tools/nac                          # interactive root shell
tools/nac uname -a                 # run a command
tools/nac run ./script.sh [args]   # run a local script on the NAC (via stdin)
tools/nac push <local> [remote]    # copy to the NAC (default: /tmp/)
tools/nac pull <remote> [local]    # copy from the NAC
tools/nac setup-key                # install your SSH public key
tools/nac config                   # print a ~/.ssh/config block
```

Optional variables: `NAC_USER` (default `root`), `NAC_PORT` (default `22`),
`NAC_KEY`, `NAC_SSH_OPTS`.

## `tools/collect-metrics`: usage & performance report

Gets a full report from the NAC and saves it on your computer. It needs no
Internet connection, so you can run it while connected to the NAC's hotspot and
analyse the results later. On the NAC it is **read-only**: nothing is written there.

```sh
export NAC_IP=192.168.1.42
tools/collect-metrics boot          # right after start-up
tools/collect-metrics idle 15       # nothing in use, 15 s CPU window
tools/collect-metrics carplay       # while CarPlay is running
```

Each run creates `metrics/<date>-<tag>/` with:

- `report.txt`:
  - system and firmware info, CPU frequency and temperature
  - state of each nac-mods mod
  - boot timeline (when each CarPlay/HMI service came up, `systemd-analyze blame`
    and critical chain)
  - CPU per process and per thread over the sample window
  - memory per process
  - `/tmp` usage, USB, CarPlay and network state
  - errors (journal and dmesg)
- `boot.svg`: the boot timeline as a chart (`--no-plot` to skip).

`metrics/` is git-ignored: reports contain your unit's IPs and logs.

## Disclaimer

This project is not affiliated with or endorsed by Stellantis, PSA, Continental
or Apple. Modifying your head unit may void your warranty. You use these scripts
at your own risk.
