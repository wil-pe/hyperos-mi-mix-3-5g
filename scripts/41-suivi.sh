#!/bin/bash
# Suit le premier demarrage d'HyperOS 4 et recupere les journaux. Lecture seule.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; J="$D/hos4_$(date +%H%M%S)"; mkdir -p "$J"
st(){ adb devices | awk 'NR>1&&NF>=2{print $2; exit}'; }
f(){ LC_ALL=C tr -d '\r' | LC_ALL=C grep -aviE 'serialno|imei|meid|iccid|imsi|msisdn'; }
t(){ ( adb shell "$1" </dev/null 2>&1 | f > "$J/$2" ) & p=$!; for i in $(seq "$3"); do kill -0 $p 2>/dev/null || break; sleep 1; done; kill $p 2>/dev/null; }
releve(){ echo "Releve des journaux..."
  t 'id; uname -r; cat /proc/version; uptime; getenforce; getprop sys.boot_completed; getprop ro.boot.bootreason; getprop ro.build.version.release; getprop ro.mi.os.version.incremental; mount | grep -E " /(data|product|vendor|mi_ext|metadata) "; df -h /data' etat.txt 20
  t 'getprop' getprop.txt 20; t 'dmesg' dmesg.txt 40; t 'logcat -b all -d -v threadtime' logcat.txt 120; t 'ps -A -o PID,PPID,USER,ETIME,NAME' processus.txt 20
  t 'ls -la /data/tombstones /data/anr /cache /sys/fs/pstore' plantages.txt 20
  t 'cat /cache/hos_logcat.txt.1 /cache/hos_logcat.txt' cache_logcat.txt 90; t 'cat /cache/hos_dmesg.txt' cache_dmesg.txt 40; t 'cat /sys/fs/pstore/console-ramoops-0' pstore.txt 40
  t 'for x in $(ls -t /data/tombstones/tombstone_?? 2>/dev/null | head -4); do echo "##### $x"; head -80 $x; done' tombstones.txt 30; }
echo "Le premier demarrage peut durer 10 a 15 minutes. Laisse le cable branche."
dern=x; deb=$(date +%s)
while [ $(( $(date +%s) - deb )) -lt 1200 ]; do
  s=$(st); [ -z "$s" ] && [ -n "$(fastboot devices 2>/dev/null)" ] && s=fastboot
  [ "$s" != "$dern" ] && { echo "$(date +%H:%M:%S) telephone : ${s:-pas encore visible}" | tee -a "$J/liaison.txt"; dern="$s"; }
  case "$s" in
    fastboot|recovery) echo "Le telephone est en mode $s : le demarrage a echoue."; [ "$s" = recovery ] && releve; break;;
    device) if [ "$(adb shell getprop sys.boot_completed </dev/null 2>/dev/null | tr -d '\r')" = 1 ]; then echo "HYPEROS 4 A DEMARRE. Pause de 60 secondes..."; sleep 60; releve; echo "TERMINE : $J"; exit 0; fi;;
  esac; sleep 3
done
[ "$(st)" = device ] && releve
echo "TERMINE sans demarrage complet : $J"
