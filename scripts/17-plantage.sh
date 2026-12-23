#!/bin/bash
# Recupere ce qui explique un plantage. Lecture seule. A lancer des que le telephone est revenu.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; J="$D/plantage_$(date +%H%M%S)"
echo "J'attends le telephone (4 minutes maximum)..."
for i in $(seq 120); do [ "$(adb devices | awk 'NR>1&&NF>=2{print $2; exit}')" = device ] && break; sleep 2; done
[ "$(adb devices | awk 'NR>1&&NF>=2{print $2; exit}')" = device ] || { echo "ARRET : telephone non visible"; exit 1; }
mkdir -p "$J"; f(){ grep -aviE 'imei|meid|iccid|imsi|msisdn|serialno'; }
a(){ adb shell "$1" </dev/null 2>&1 | tr -d '\r' | f; }
a 'uptime; getprop | grep -iE "boot.reason|bootreason|boot_completed|crash"; ls -la /cache/ /sys/fs/pstore /data/tombstones /data/anr' > "$J/etat.txt"
a 'dumpsys dropbox | tail -60; for t in system_server_crash system_server_watchdog SYSTEM_TOMBSTONE SYSTEM_LAST_KMSG SYSTEM_BOOT; do echo "#### $t"; dumpsys dropbox --print $t | tail -120; done' > "$J/dropbox.txt"
a 'for n in 3 2 1; do cat /cache/hos_logcat.txt.$n; done; cat /cache/hos_logcat.txt' > "$J/hos_logcat.txt"
a 'cat /cache/hos_dmesg.txt; echo ====; cat /sys/fs/pstore/*' > "$J/noyau.txt"
a 'logcat -b all -d -v threadtime' > "$J/logcat.txt"
wc -l "$J"/*; echo "TERMINE : $J"
