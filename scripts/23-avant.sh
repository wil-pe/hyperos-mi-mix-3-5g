#!/bin/bash
# Enregistre en direct le passage a la camera avant. Lecture seule.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; J="$D/avant_$(date +%H%M%S)"
[ "$(adb devices | awk 'NR>1&&NF>=2{print $2; exit}')" = device ] || { echo "ARRET : telephone non visible (debogage USB active ?)"; exit 1; }
mkdir -p "$J"; f(){ grep -aviE 'imei|meid|iccid|imsi|msisdn|serialno|ssid'; }
adb logcat -G 16M </dev/null 2>/dev/null; adb logcat -b all -c </dev/null 2>/dev/null
echo "FERME l'appareil photo s'il est ouvert."; printf "Appuie sur Entree quand c'est fait : "; read -r _
adb logcat -b all -v threadtime </dev/null > "$J/brut.txt" 2>/dev/null & L=$!
echo ">>> Tu as 30 secondes : ouvre le slider, lance l'appareil photo, passe a la camera AVANT, attends le message."
sleep 30; kill $L 2>/dev/null; wait $L 2>/dev/null
f < "$J/brut.txt" > "$J/logcat.txt"; rm -f "$J/brut.txt"
adb shell dumpsys media.camera </dev/null 2>/dev/null | head -80 > "$J/cameras.txt"
adb shell 'for x in $(ls -t /data/tombstones/tombstone_?? | head -12); do grep -q camera $x && { echo "##### $x"; head -120 $x; }; done' </dev/null > "$J/tombstones.txt" 2>&1
echo "TERMINE : $J ($(wc -l < "$J/logcat.txt" | tr -d ' ') lignes)"
