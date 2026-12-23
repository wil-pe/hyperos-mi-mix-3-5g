#!/bin/bash
# Mesure ce qui consomme le processeur au repos. Lecture seule.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; J="$D/mesure_$(date +%H%M%S).txt"
[ "$(adb devices | awk 'NR>1&&NF>=2{print $2; exit}')" = device ] || { echo "ARRET : telephone non visible (debogage USB active ?)"; exit 1; }
U=$(adb shell 'cut -d. -f1 /proc/uptime' </dev/null | tr -d '\r'); if [ "${U:-0}" -lt 600 ]; then W=$((600-U)); echo "Demarre depuis $((U/60)) min : j'attends $((W/60+1)) min que ca se calme. Ne touche a rien."; sleep $W; fi
echo "Laisse le telephone sur l'accueil, sans le toucher (30 secondes)..."; sleep 10
adb shell 'uptime; echo "## processus"; top -b -n 2 -d 8 -m 40 -s 3 -o PID,USER,%CPU,RES,ARGS; echo "## memoire"; cat /proc/meminfo | head -8; cat /proc/swaps; echo "## temperature"; dumpsys thermalservice | grep -E "Temperature\{" | head -12; echo "## compilation"; dumpsys package dexopt | grep -A3 -E "^ *\[(com.android.camera|com.android.settings|com.miui.home|com.android.systemui)\]"; echo "## batterie"; dumpsys battery | grep -E "level|temperature|status"' </dev/null 2>&1 | tr -d '\r' > "$J"
echo "## correctif capteur tactile : $(adb shell 'if grep -q sensors.touch /vendor/etc/sensors/hals.conf; then echo ABSENT; else echo INSTALLE; fi' </dev/null | tr -d '\r')" >> "$J"
L="$(mktemp)"; adb logcat -T 1 -v brief </dev/null > "$L" 2>/dev/null & p=$!; sleep 10; kill $p 2>/dev/null; wait $p 2>/dev/null
echo "## journal : qui ecrit le plus (10 s)" >> "$J"; sed -E 's/^(.\/[^(]*)\(.*/\1/' "$L" | sort | uniq -c | sort -rn | head -15 >> "$J"
echo "## nouvelles lignes de journal par seconde : $(( $(wc -l < "$L") / 10 ))" >> "$J"; rm -f "$L"
echo "Les plus gourmands :"; awk '/^ *PID /{n++;next} /^##/{if(n)exit} n==2 && $3+0>=1{print "  " $3 " %  " $5}' "$J" | sort -rn | cut -c1-90 | head -8; grep -E "^## (correctif|nouvelles)" "$J"; echo "TERMINE : $J"
