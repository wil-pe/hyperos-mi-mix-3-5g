#!/bin/bash
# Releve LECTURE SEULE de LineageOS en marche (modele pour HyperOS). N'inclut ni IMEI, ni numero de serie, ni comptes.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; O="$D/releve-lineage"; mkdir -p "$O"
S=$(adb devices | awk 'NR>1&&NF>=2{print $2; exit}')
[ "$S" = device ] || { echo "ARRET : telephone non autorise (etat : ${S:-aucun}). Active le debogage USB et accepte la fenetre."; exit 1; }
f(){ grep -viE 'serial|imei|meid|iccid|imsi|bt.*addr|mac.?addr|ssid|msisdn|phone.?number|cpuid'; }
s(){ adb shell "$1" </dev/null 2>&1 | tr -d '\r' | f > "$O/$2"; echo "ok $2"; }
s 'getprop' getprop.txt
s 'mount; echo; df -h; echo; cat /proc/version; getenforce' systeme.txt
s 'lshal -itp 2>/dev/null; echo; service list' services.txt
s 'pm list features; pm list packages -s' paquets.txt
s 'cat /vendor/etc/vintf/manifest.xml; ls /vendor/etc/vintf/manifest /odm/etc/vintf 2>/dev/null' vintf.txt
s 'cat /vendor/etc/fstab.qcom; ls -la /vendor/etc/init /vendor/bin/hw' vendor.txt
s 'dumpsys media.camera | grep -iE "number of|camera id|facing|Device [0-9]" | head -40; dumpsys sensorservice | grep -E "^0x|^ *[0-9a-fx]+\)" | head -60' materiel.txt
echo "TERMINE : releve dans $O"
