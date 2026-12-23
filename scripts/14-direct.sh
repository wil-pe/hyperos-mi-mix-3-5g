#!/bin/bash
# Capture en direct d'HyperOS pendant qu'il est sur le logo. Lecture seule.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; J="$D/direct_$(date +%H%M%S)"
S=$(adb devices | awk 'NR>1&&NF>=2{print $2; exit}'); [ "$S" = device ] || { echo "ARRET : etat adb = ${S:-aucun}"; exit 1; }
mkdir -p "$J"
f(){ grep -viE 'serialno|imei|meid|iccid|imsi|msisdn'; }
t(){ # commande avec limite de temps (compatible macOS)
  ( adb shell "$1" </dev/null 2>&1 | tr -d '\r' | f > "$J/$2" ) & p=$!; for i in $(seq "$3"); do kill -0 $p 2>/dev/null || break; sleep 1; done; kill $p 2>/dev/null; echo "ok $2 ($(wc -l < "$J/$2" | tr -d ' ') lignes)"; }
t 'getprop' getprop.txt 20
t 'id; getenforce; uptime; cat /proc/version; mount | grep -E " /(data|cache|product|vendor|mi_ext) "; df -h /data' etat.txt 20
t 'ps -A -o PID,PPID,USER,STAT,ETIME,NAME' processus.txt 20
t 'logcat -b all -d -v threadtime' logcat.txt 60
t 'dmesg' dmesg.txt 30
t 'service list' services.txt 20
t 'ls -la /data/tombstones /data/anr /data/system/dropbox /cache' plantages.txt 20
t 'for x in $(ls -t /data/tombstones/tombstone_?? 2>/dev/null | head -4); do echo "##### $x"; head -90 $x; done' tombstones.txt 30
echo "TERMINE : $J"
