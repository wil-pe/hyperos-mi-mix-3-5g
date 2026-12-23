#!/bin/bash
# Relance HyperOS 4 une fois, puis recupere la trace de l'echec avec TWRP. N'ecrit et n'efface RIEN sur le telephone.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; IMG="$D/twrp-3.7.1_12-dynamic-andromeda.img"; J="$D/diag_$(date +%H%M%S)"
stop(){ echo; echo "ARRET : $1"; exit 1; }
st(){ adb devices | awk 'NR>1&&NF>=2{print $2; exit}'; }
fb(){ fastboot devices | awk 'NF{print $2; exit}'; }
f(){ tr -d '\r' | LC_ALL=C grep -aviE 'serialno|imei|meid|iccid|imsi|msisdn'; }
mkdir -p "$J"
[ -n "$(fb)" ] || { echo "Mets le telephone en FASTBOOT : maintiens Volume BAS + Marche ENSEMBLE jusqu'a voir FASTBOOT (10 a 20 s). J'attends 3 minutes..."; for i in $(seq 90); do [ -n "$(fb)" ] && break; sleep 2; done; }
[ -n "$(fb)" ] || stop "telephone non detecte en fastboot"
fastboot getvar product 2>&1 </dev/null | grep -q andromeda || stop "ce n'est pas un andromeda en fastboot"
fastboot boot "$D/hyperos4/boot-diag.img" </dev/null || stop "demarrage d'essai refuse"
echo; echo "############################################################"
echo "#  MAINTENANT : maintiens VOLUME BAS (seul), sans lacher,   #"
echo "#  jusqu'a voir FASTBOOT. Ca peut prendre 1 a 2 minutes.    #"
echo "############################################################"; printf '\a'
sleep 8; r=rien
for i in $(seq 500); do
  [ -n "$(fb)" ] && { r=fastboot; break; }
  if [ "$(st)" = device ]; then
    [ $r = rien ] && { r=adb; echo "Android repond : je releve ses journaux en direct."; }
    adb shell 'dmesg' </dev/null 2>/dev/null | f > "$J/direct_dmesg.txt.n" && [ -s "$J/direct_dmesg.txt.n" ] && mv "$J/direct_dmesg.txt.n" "$J/direct_dmesg.txt"
    adb shell 'logcat -b all -d -v threadtime' </dev/null 2>/dev/null | f > "$J/direct_logcat.txt.n" && [ -s "$J/direct_logcat.txt.n" ] && mv "$J/direct_logcat.txt.n" "$J/direct_logcat.txt"
    [ "$(adb shell getprop sys.boot_completed </dev/null 2>/dev/null | tr -d '\r')" = 1 ] && { echo "DEMARRE ! Dis-le a Claude : $J"; exit 0; }
  fi
  sleep 2
done
echo "Etat : $r" | tee "$J/etat.txt"
if [ -z "$(fb)" ]; then
  echo "Le telephone n'est pas revenu en fastboot. Maintiens Volume BAS + Marche ENSEMBLE jusqu'a voir FASTBOOT. J'attends 3 minutes..."
  for i in $(seq 90); do [ -n "$(fb)" ] && break; sleep 2; done
fi
[ -n "$(fb)" ] || stop "pas de fastboot. Dossier : $J"
fastboot boot "$IMG" </dev/null || stop "TWRP refuse de demarrer"
echo "TWRP demarre. S'il demande un mot de passe : Cancel. Ni Wipe, ni Format."
k=0; for i in $(seq 90); do [ "$(st)" = recovery ] && k=$((k+1)) || k=0; [ $k -ge 3 ] && break; sleep 2; done; [ $k -ge 3 ] || stop "TWRP non detecte. Dossier : $J"
adb shell 'ls -la /sys/fs/pstore /cache; mount | grep -E "pstore|cache"' </dev/null 2>&1 | f > "$J/liste.txt"
adb shell 'mount -t pstore pstore /sys/fs/pstore 2>/dev/null; cat /sys/fs/pstore/console-ramoops*' </dev/null 2>/dev/null | f > "$J/console.txt"
adb shell 'cat /sys/fs/pstore/dmesg-ramoops* 2>/dev/null' </dev/null 2>/dev/null | f > "$J/panique.txt"
adb exec-out 'cat /sys/fs/pstore/pmsg-ramoops* 2>/dev/null' </dev/null 2>/dev/null | LC_ALL=C tr -c '[:print:]\n' '\n' | LC_ALL=C grep -aE '.{6,}' | f > "$J/pmsg.txt"
adb shell 'mount /cache 2>/dev/null; cat /cache/hos_logcat.txt.1 /cache/hos_logcat.txt' </dev/null 2>/dev/null | f > "$J/cache_logcat.txt"
adb shell 'cat /cache/hos_dmesg.txt' </dev/null 2>/dev/null | f > "$J/cache_dmesg.txt"
adb shell 'ls -la /cache/recovery; for x in /cache/recovery/command /cache/recovery/last_log /cache/recovery/last_log.1 /cache/recovery/last_kmsg /cache/recovery/last_kmsg.1; do [ -f $x ] && { echo "##### $x"; cat $x; }; done; echo "##### misc"; dd if=/dev/block/by-name/misc bs=2048 count=1 2>/dev/null | tr -c "[:print:]" "\n" | grep -E ".{4,}"' </dev/null 2>/dev/null | f > "$J/recovery.txt"
wc -l "$J"/*.txt | awk '{print "  "$1" lignes "$2}' | sed "s#$J/##"
echo "TERMINE : $J"
echo "Laisse le telephone dans TWRP, sans rien toucher."
