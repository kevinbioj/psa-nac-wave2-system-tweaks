# carplay-fast-start

**Target:** NAC Wave 2, firmware `21.08.90.52`. **Status:** ✅ applies cleanly with
no side effects, but ❌ **no effect on CarPlay start-up**. Despite its name, this mod
does not touch CarPlay.

> **Why the name is wrong.** This mod was built on the belief that `atb_up.sh` sets
> up CarPlay's USB link. It doesn't (see below). A first test on the car seemed to
> show CarPlay starting much faster, but the NAC had been rebooted with the CarPlay
> screen showing. In that case the stock "last user context" (LUC) boot path already
> starts CarPlay early with a CPU boost. With that bias removed, the mod makes no
> difference.

## What the script really does

`/usr/sbin/atb_up.sh` is started by the udev rule `80-ATB-CN.rules`
(through `ovip-sys-atb-usb.service`). It runs when the **internal telematics box
(ATB2)** shows up as a USB network device, which happens at boot. It renames that
interface to `usb_atb2_cn` and sets the default route through it. The iPhone's
CarPlay link is a different interface (`/usr/bin/carplay_ncm.sh`).

The very first thing the script does is:

```sh
/bin/sleep 20
```

That is a fixed 20 seconds of waiting before anything happens, whether the
interface is ready or not. The mod brings the telematics data link up about 19 s
sooner after boot. It has no visible effect on CarPlay.

## The fix

`apply.sh` replaces only that line with a wait that stops as soon as the
interface responds:

```sh
i=0
while [ $i -lt 8 ]; do
	/sbin/ifconfig "$1" >/dev/null 2>&1 && break
	/bin/sleep 1
	i=$((i+1))
done
/bin/sleep 1
```

It waits until the interface (`$1`) can be queried, at most 8 s, then waits 1 s more
before carrying on. The rest of the file is not changed.

The script edits the file in place rather than shipping a full replacement, so this
repo contains none of the vendor's code. If the file doesn't contain exactly one
`/bin/sleep 20` line, it stops and changes nothing.

## Files touched

| File | Change | Backup |
|---|---|---|
| `/usr/sbin/atb_up.sh` | `sleep 20` → adaptive wait | `/usr/sbin/atb_up.sh.orig` |

## Apply / revert

```sh
tools/nac run old/carplay-fast-start/apply.sh
tools/nac run old/carplay-fast-start/revert.sh
```

Takes effect at the next boot (or whenever the telematics box re-enumerates).

## Notes

- To start CarPlay sooner at boot, use [`carplay-iphone-boost`](../../carplay-iphone-boost/),
  or turn the car off with the CarPlay screen showing (stock LUC behaviour).
- If the telematics link (connected services, eCall data) misbehaves, raise the cap
  (`8` → `12`) in `apply.sh` (run `revert.sh` first), or simply revert.
