#!/bin/sh
# =====================================================================
# tools/nac-metrics.sh  -  usage & performance report for a NAC Wave 2
# Target: PSA/Stellantis NAC Wave 2, firmware 21.08.90.52
#
# RUNS ON THE HEAD UNIT (as root). STRICTLY READ-ONLY: it writes nothing,
# changes nothing, and prints the whole report to stdout. Normally run
# from your computer through tools/collect-metrics, which saves it.
#
# Usage:  nac-metrics.sh [tag] [sample-seconds]
#   tag             free label for the situation, e.g. idle / carplay / boot
#   sample-seconds  CPU measurement window (default 10)
# =====================================================================
TAG="${1:-snapshot}"
SAMPLE="${2:-10}"
case "$SAMPLE" in ''|*[!0-9]*) SAMPLE=10;; esac

export XDG_RUNTIME_DIR=/tmp
have() { command -v "$1" >/dev/null 2>&1; }
sec() { printf '\n\n##### %s\n' "$*"; }
sub() { printf '\n--- %s\n' "$*"; }
# run a command with a time limit (old busybox timeout wants -t N, newer N)
if timeout -t 1 true >/dev/null 2>&1; then TMO="-t"; elif timeout 1 true >/dev/null 2>&1; then TMO=""; else TMO="none"; fi
tmo() {
    t=$1; shift
    case "$TMO" in
        none) "$@" 2>&1 ;;
        -t)   timeout -t "$t" "$@" 2>&1 ;;
        *)    timeout "$t" "$@" 2>&1 ;;
    esac
}
mono() {  # unit -> seconds since boot it became active (or "-")
    v=$(systemctl show -p ActiveEnterTimestampMonotonic "$1" 2>/dev/null | cut -d= -f2)
    case "$v" in ''|0) echo "-";; *) awk -v u="$v" 'BEGIN{printf "%.1f", u/1000000}';; esac
}

echo "NAC METRICS REPORT  tag=$TAG  sample=${SAMPLE}s  format=1"

# ---------------------------------------------------------------------
sec "1. SYSTEM"
sub date / uptime / load
date; cat /proc/uptime; cat /proc/loadavg
sub kernel
uname -a
sub firmware
grep -iE 'version|release|build|date' /tmp/BuildInfo.txt 2>/dev/null | head -15 \
  || echo "(no /tmp/BuildInfo.txt)"
sub cpu
grep -E 'processor|model name|Hardware|BogoMIPS' /proc/cpuinfo | sort | uniq -c
for c in /sys/devices/system/cpu/cpu[0-9]*; do
    [ -d "$c/cpufreq" ] && echo "$(basename $c): gov=$(cat $c/cpufreq/scaling_governor 2>/dev/null) cur=$(cat $c/cpufreq/scaling_cur_freq 2>/dev/null) min=$(cat $c/cpufreq/scaling_min_freq 2>/dev/null) max=$(cat $c/cpufreq/scaling_max_freq 2>/dev/null)"
done
sub temperature
for z in /sys/class/thermal/thermal_zone*; do
    [ -f "$z/temp" ] && echo "$(basename $z) $(cat $z/type 2>/dev/null): $(cat $z/temp)"
done
echo "(millidegrees C)"

# ---------------------------------------------------------------------
sec "2. NAC-MODS STATE"
st() { printf '%-26s %s\n' "$1" "$2"; }
if grep -qE 'nac-mods|adaptive wait' /usr/sbin/atb_up.sh 2>/dev/null; then st carplay-fast-start APPLIED; else st carplay-fast-start no; fi
if grep -q 'nac-mods: carplay-boot-priority' /etc/systemd/system/cgroups/staged-boot.sh 2>/dev/null; then st carplay-boot-priority APPLIED; else st carplay-boot-priority no; fi
if [ -f /etc/udev/rules.d/61-nac-mods-carplay-iphone-boost.rules ]; then st carplay-iphone-boost APPLIED; else st carplay-iphone-boost no; fi
if grep -q 'nac-mods: ui-60fps' /usr/bin/ovip-sys-framerate-reduction.sh 2>/dev/null; then st ui-60fps APPLIED; else st ui-60fps no; fi
if grep -q 'nac-mods: qml-gc-tuning' /etc/systemd/system.conf 2>/dev/null; then st qml-gc-tuning APPLIED; else st qml-gc-tuning no; fi
st "HMI GC env" "$(tr '\0' '\n' < /proc/$(pidof UIFwkMasterProcess 2>/dev/null | cut -d' ' -f1)/environ 2>/dev/null | grep -E 'QV4_MM|OVIP_UIFWK' | tr '\n' ' ')"
st screen-cache "$([ -f /usr/share/ovip/ScreenManager/UIFWKCacheStrategy.txt.orig ] && echo "APPLIED ($(grep -c CACHE_NONE /usr/share/ovip/ScreenManager/UIFWKCacheStrategy.txt) x CACHE_NONE)" || echo no)"
for f in /etc/mms.conf /var/lib/mms/mms.conf; do
    if [ -f "$f" ]; then st "mms $f" "$(grep '^verbose_level' $f || echo 'verbose_level: (absent)')"; else st "mms $f" "(file absent)"; fi
done
st "dlt offline trace" "$(grep -E '^#?OfflineTraceDirectory' /etc/dlt.conf 2>/dev/null | head -1)"
st "dlt LoggingLevel" "$(grep -E '^LoggingLevel' /etc/dlt.conf 2>/dev/null | head -1)"
for s in top topmem ovip-sys-diskfree-statistic ovip-core-audio-pulse-monitor; do
    l=$(readlink /etc/systemd/system/$s.service 2>/dev/null)
    st "service $s" "$([ "$l" = /dev/null ] && echo MASKED || echo "$(systemctl is-active $s.service 2>/dev/null)")"
done
for s in ovip-core-nav-gposlog-navigation ovip-core-ssw-lvds-tracer ovip-sys-mirrorlink oip-pi-mirrorlink ovip-sys-connsrv-androidauto oip-pi-androidauto ovip-core-media-cdcandriver ovip-sys-brw-webbrowser; do
    st "candidate $s" "$(systemctl is-active $s.service 2>/dev/null)"
done
st "radio logos backup" "$([ -f /media/datastore/radio/stationLogos.orig.tgz ] && echo present || echo none)"
st "framerate reasons" "$(cat /run/framerate-reduction.txt 2>/dev/null | tr '\n' ' ')(empty = default: 30 fps stock, 60 fps with ui-60fps)"
st "last HMI app (LUC)" "$(cat /Data/mnt-wt/ovip-sys-hmi-uifwkmasterprocess/node/hmi-ovip-luc-application.txt 2>/dev/null | tr -d '\0' | head -c 120)"
st "last audio src (LUC)" "$(cat /Data/mnt-wt/ovip-core-audio-system-adapter/user/1/FILE_OVIP_LUC_AUDIO_SRC 2>/dev/null | tr -d '\0' | head -c 120)"

# ---------------------------------------------------------------------
sec "3. BOOT TIMELINE (seconds after kernel start, when each unit became active)"
for u in wayland usbmgr mms mms-device-monitor luc-manager focussed.target \
         ovip-sys-start-unfocussed-staged navapp ovip-sys-radio-app ovip-sys-media-app \
         iptables oip-pi-dynamicfirewall ovip-sys-speech-app ovip-sys-conn-phone-app \
         ovip-sys-conn-internet-app ovip-sys-hmi-settings ovip-sys-conn-bluetooth-app \
         ovip-sys-conn-addressbook-app oip-pi-dipo ovip-sys-conn-carplayapplication \
         ovip-sys-connsrv-androidauto ovip-sys-mirrorlink ovip-sys-start-fullUserMode \
         unfocussed.target ovip-sys-atb-usb ovip-sys-conn-tbmmanager-app \
         luc@sk-boost-carplay luc@event-media default-cgroup lazy.target; do
    case "$u" in *.target) n=$u;; *) n=$u.service;; esac
    printf '%8s  %s\n' "$(mono $n)" "$n"
done | sort -n
sub "system_status.txt (persistent: boots + RECOVER = service failures/restarts)"
tail -80 /var/lib/systemd/system_status.txt 2>/dev/null
sub "RECOVER events (all, counted per service)"
grep 'RECOVER' /var/lib/systemd/system_status.txt 2>/dev/null | sort | uniq -c | sort -rn | head -30
sub "systemd-analyze time"
tmo 30 systemd-analyze time
sub "systemd-analyze blame (top 40)"
tmo 40 systemd-analyze blame | head -40
sub "critical-chain CarPlay app"
tmo 30 systemd-analyze critical-chain ovip-sys-conn-carplayapplication.service
sub "LUC / boost journal"
journalctl -b --no-pager -u luc-manager.service -u 'luc@sk-boost-carplay.service' -u 'luc@event-media.service' 2>/dev/null | tail -40

# ---------------------------------------------------------------------
sec "4. CPU (measured over ${SAMPLE}s)"
sub "per-core / global"
if have mpstat; then tmo $((SAMPLE + 10)) mpstat -P ALL 1 3 | tail -20; fi
sub "top processes (procps top, 2nd sample = the ${SAMPLE}s window)"
# keep only the 2nd snapshot (procps header "top - ...", busybox header "Mem: ...")
second() { awk '/^(top -|Mem:)/{n++} n==2'; }
top -b -n 2 -d "$SAMPLE" 2>/dev/null | second | head -45
sub "top threads"
top -b -H -n 2 -d 3 2>/dev/null | second | head -30
sub "cgroups cpu.shares"
for g in /sys/fs/cgroup/cpu /sys/fs/cgroup/cpu/*/ /sys/fs/cgroup/cpu/*/*/; do
    [ -f "$g/cpu.shares" ] && printf '%6s  %s\n' "$(cat $g/cpu.shares)" "$g"
done 2>/dev/null | head -40

# ---------------------------------------------------------------------
sec "5. MEMORY"
sub meminfo
grep -E 'MemTotal|MemFree|MemAvailable|Buffers|^Cached|SwapTotal|Shmem|Slab|CmaTotal|CmaFree' /proc/meminfo
sub free
free
sub "top 30 processes by RSS (kB)"
for s in /proc/[0-9]*/status; do
    awk '/^Name:/{n=$2} /^Pid:/{p=$2} /^VmRSS:/{r=$2} END{if(r) printf "%8d  %6s  %s\n", r, p, n}' "$s" 2>/dev/null
done | sort -rn | head -30
sub "tmpfs usage (RAM)"
df -h 2>/dev/null | grep -E 'tmpfs|Filesystem'
sub "biggest dirs in /tmp (kB)"
du -s /tmp/* 2>/dev/null | sort -rn | head -15

# ---------------------------------------------------------------------
sec "6. STORAGE / IO"
df -h 2>/dev/null
sub iostat
if have iostat; then tmo 15 iostat 2 2 | tail -25; fi

# ---------------------------------------------------------------------
sec "7. SERVICES"
sub "failed units"
systemctl --failed --no-pager 2>/dev/null | head -30
sub "running service count"
systemctl list-units --type=service --no-pager 2>/dev/null | grep -c running
sub "processes / threads"
echo "processes: $(ls -d /proc/[0-9]* | wc -l)  threads: $(ls -d /proc/[0-9]*/task/* 2>/dev/null | wc -l)"

# ---------------------------------------------------------------------
sec "8. CARPLAY / USB / NETWORK"
sub lsusb
lsusb 2>/dev/null
sub "Apple devices (sysfs)"
for d in /sys/bus/usb/devices/*; do
    [ "$(cat $d/idVendor 2>/dev/null)" = 05ac ] && echo "$(basename $d) 05ac:$(cat $d/idProduct) $(cat $d/product 2>/dev/null) speed=$(cat $d/speed 2>/dev/null)"
done
sub "USB OTG role"
cat /sys/bus/platform/devices/ci_hdrc.0/inputs/usbmode 2>/dev/null; cat /sys/bus/platform/devices/ci_hdrc.0/role 2>/dev/null
sub interfaces
ip addr 2>/dev/null || ifconfig -a
sub routes
ip route 2>/dev/null || route -n
sub "ATB link journal"
journalctl -b --no-pager -u ovip-sys-atb-usb.service 2>/dev/null | tail -15
sub "CarPlay daemon / app journal (last 40)"
journalctl -b --no-pager -u oip-pi-dipo.service -u ovip-sys-conn-carplayapplication.service 2>/dev/null | tail -40

# ---------------------------------------------------------------------
sec "9. ERRORS"
sub "journal err+ (this boot, last 60)"
journalctl -b -p err --no-pager 2>/dev/null | tail -60
sub "dmesg (last 50)"
dmesg 2>/dev/null | tail -50

# ---------------------------------------------------------------------
sec "10. FULL PROCESS LIST"
ps 2>/dev/null

printf '\n\nEND OF REPORT\n'
