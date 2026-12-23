#!/bin/bash
# Finition HyperOS 4 : optimise les applis, met en sommeil quelques services chinois inutiles, puis teste les applis une par une.
# Rien n'est efface. Reactiver les services mis en sommeil : bash 45-finition.sh --reactiver
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; O="$D/finition_$(date +%H%M%S).txt"
a(){ adb shell "$1" </dev/null 2>&1 | LC_ALL=C tr -d '\r' | LC_ALL=C grep -aviE 'serialno|imei|meid|iccid|imsi|msisdn'; }
[ "$(adb devices | awk 'NR>1&&NF>=2{print $2; exit}')" = device ] || { echo "ARRET : telephone non detecte (demarre, cable branche)"; exit 1; }
# catchlog = collecteur de journaux ; eid/ifaa/soter = identite et paiement chinois ; hybrid = mini-applis chinoises ; ab = statistiques
L="com.bsp.catchlog com.rongcard.eid org.ifaa.aidl.manager com.tencent.soter.soterserver com.miui.hybrid com.xiaomi.ab"
if [ "$1" = --reactiver ]; then for p in $L; do a "pm enable --user 0 $p"; done; exit 0; fi
echo "Deverrouille l'ecran du telephone et laisse-le allume. J'attends 20 secondes..."; sleep 20
echo "1/4 services chinois inutiles"; echo "## sommeil" > "$O"
for p in $L; do a "pm list packages $p | grep -qx package:$p && pm disable-user --user 0 $p" >> "$O"; done
echo "2/4 optimisation des applis (2 a 5 minutes)"; echo "## compilation" >> "$O"
for p in com.android.camera com.miui.gallery com.android.deskclock com.miui.videoplayer com.miui.home com.android.systemui com.android.settings com.android.contacts com.android.mms com.android.incallui; do
  printf "   %s : " "$p"; R=$(a "cmd package compile -m speed $p" | tail -1); echo "$R"; echo "$p : $R" >> "$O"; done
echo "3/4 test des applis (ne touche pas l'ecran)"; a 'logcat -b crash -c; input keyevent KEYCODE_WAKEUP; svc power stayon usb' >/dev/null
echo "## test" >> "$O"
t(){ # nom, paquet, commande am
  a "am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null; sleep 1; $3" >> "$O"; sleep 8
  V=$(a "pidof $2" | tr -d ' \n'); P=$(a "logcat -b crash -d" | grep -c "Process: $2")
  if [ -z "$(a "pm path $2" | grep package:)" ]; then R="ABSENTE"; elif [ "$P" -gt 0 ]; then R="PLANTE ($P)"; elif [ -n "$V" ]; then R="OK"; else R="pas lancee"; fi
  echo "   $1 : $R"; echo "RESULTAT $1 : $R" >> "$O"; }
m(){ echo "am start -W -n \$(cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER $1 | tail -1)"; }
t "Appareil photo Xiaomi" com.android.camera "am start -W -n com.android.camera/.Camera"
t "Galerie" com.miui.gallery "$(m com.miui.gallery)"; t "Horloge" com.android.deskclock "$(m com.android.deskclock)"; t "Video" com.miui.videoplayer "$(m com.miui.videoplayer)"
t "Reglages" com.android.settings "am start -W -a android.settings.SETTINGS"; t "Telephone" com.android.contacts "$(m com.android.contacts)"; t "Play Store" com.android.vending "$(m com.android.vending)"
a 'am start -a android.intent.action.MAIN -c android.intent.category.HOME; svc power stayon false' >/dev/null
echo "4/4 releve"
{ echo "## emplacements"; a 'for p in com.google.android.gms com.google.android.gsf com.android.vending com.android.camera com.miui.gallery com.google.android.webview; do echo "$p : $(pm path $p | head -1)"; done'
  echo "## plantages"; a 'logcat -b crash -d -v threadtime | tail -300'
  echo "## services en boucle"; a 'getprop | grep -E "init.svc\..*restarting"'
  echo "## nfc"; a 'dumpsys nfc | head -12; ls -la /data/tombstones 2>&1 | tail -20; logcat -d | grep -cE "NFCC Maybe in Standby"'
  echo "## erreurs les plus frequentes"; a 'logcat -b events -d | grep am_wtf | cut -d, -f3-5 | sort | uniq -c | sort -rn | head -15; echo "nits : $(logcat -d | grep -c "requesting nits")"'
  echo "## luminosite"; a 'dumpsys display | grep -E "mNits|mBacklight|mBrightness=|loadedFrom|mLoadedFrom" | cut -c1-220 | head -20'
  echo "## memoire"; a 'head -5 /proc/meminfo; cat /proc/swaps; uptime'
  echo "## camera"; a 'logcat -d | grep -aE "hos_slider|CameraService: |com.android.camera" | tail -80'; } >> "$O"
echo; echo "TERMINE : $O"
echo "Dans 10 minutes, tu peux mesurer le gain : bash 26-mesure.sh"
