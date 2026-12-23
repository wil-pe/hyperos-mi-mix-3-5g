#!/bin/bash
# Mesure ce qui consomme le processeur au repos. Lecture seule.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; J="$D/mesure_$(date +%H%M%S).txt"
[ "$(adb devices | awk 'NR>1&&NF>=2{print $2; exit}')" = device ] || { echo "ARRET : telephone non visible (debogage USB active ?)"; exit 1; }
echo "Laisse le telephone sur l'accueil, sans le toucher (30 secondes)..."; sleep 10
adb shell 'uptime; echo "## processus"; top -b -n 2 -d 8 -m 25 -o PID,USER,%CPU,RES,ARGS; echo "## memoire"; cat /proc/meminfo | head -8; cat /proc/swaps; echo "## temperature"; dumpsys thermalservice | grep -E "Temperature\{" | head -12; echo "## compilation"; dumpsys package dexopt | grep -A3 -E "^ *\[(com.android.camera|com.android.settings|com.miui.home|com.android.systemui)\]"; echo "## batterie"; dumpsys battery | grep -E "level|temperature|status"' </dev/null 2>&1 | tr -d '\r' > "$J"
timeout_() { adb logcat -v brief </dev/null 2>/dev/null & p=$!; sleep 5; kill $p 2>/dev/null; }
echo "## lignes de journal en 5 s : $(timeout_ | wc -l | tr -d ' ')" >> "$J"
grep -A9 "^ *PID" "$J" | tail -9; tail -1 "$J"; echo "TERMINE : $J"
