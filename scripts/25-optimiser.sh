#!/bin/bash
# Optimise (compile) les applis principales d'HyperOS. N'efface rien.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
[ "$(adb devices | awk 'NR>1&&NF>=2{print $2; exit}')" = device ] || { echo "ARRET : telephone non visible (debogage USB active ?)"; exit 1; }
echo "Garde le telephone branche. Il peut chauffer un peu."
for p in com.android.camera com.android.settings com.miui.home com.android.systemui com.miui.gallery com.miui.securitycenter com.google.android.inputmethod.latin com.android.inputmethod.latin; do
  adb shell pm path $p </dev/null 2>/dev/null | grep -q package: || continue
  printf "%-42s" "$p"; adb shell cmd package compile -m speed -f $p </dev/null 2>&1 | tr -d '\r' | tail -1
done
printf "%-42s" "autres applis (plusieurs minutes)"; adb shell cmd package compile -m speed-profile -a </dev/null 2>&1 | tr -d '\r' | tail -1
echo "TERMINE. Redemarre le telephone pour bien en profiter."
