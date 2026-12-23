#!/bin/bash
# Mi MIX 3 5G : demarre TWRP "dynamic" EN MEMOIRE (rien n'est installe) et copie les
# partitions d'identite du telephone vers le Mac. N'ecrit sur aucune partition.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; T="twrp-3.7.1_12-dynamic-andromeda.img"
exec > >(tee "$D/sauvegarde.txt") 2>&1
stop(){ echo "ARRET : $1"; sleep 1; exit 1; }
st(){ adb devices | awk 'NR>1&&NF>=2{print $2; exit}'; }
fb(){ fastboot devices | awk 'NF{print $2; exit}'; }
IMG="$D/$T"; [ -f "$IMG" ] || IMG="$HOME/Downloads/$T"
[ -f "$IMG" ] || stop "$T introuvable (dans MIUIPROJECT ou Telechargements)"
[ "$(head -c 8 "$IMG")" = 'ANDROID!' ] || stop "l'image TWRP n'est pas valide, retelecharge-la"
shasum -a 256 "$IMG"
S=$(st)
if [ "$S" != recovery ]; then
  if [ -z "$(fb)" ]; then
    [ "$S" = unauthorized ] && stop "accepte la fenetre 'Autoriser le debogage USB' sur le telephone, puis relance"
    [ "$S" = device ] || stop "telephone non detecte"
    [ "$(adb shell getprop ro.product.device </dev/null | tr -d '\r')" = andromeda ] || stop "ce n'est pas un andromeda"
    adb reboot bootloader; echo "passage en fastboot..."
    for i in $(seq 40); do [ -n "$(fb)" ] && break; sleep 2; done
  fi
  [ -n "$(fb)" ] || stop "fastboot non detecte"
  fastboot getvar product 2>&1 | grep -q andromeda || stop "ce n'est pas un andromeda"
  fastboot getvar unlocked 2>&1 | grep -q yes || stop "bootloader verrouille"
  fastboot boot "$IMG" || stop "TWRP refuse de demarrer"
  echo "attente de TWRP..."
  for i in $(seq 60); do [ "$(st)" = recovery ] && break; sleep 2; done
fi
[ "$(st)" = recovery ] || stop "TWRP non detecte par adb"
# l'USB peut couper un instant au demarrage : attendre 3 reponses de suite
V=""; ok=0
for i in $(seq 60); do
  N=$(adb shell getprop ro.twrp.version </dev/null 2>/dev/null | tr -d '\r')
  if [ -n "$N" ]; then V="$N"; ok=$((ok+1)); else ok=0; fi
  [ $ok -ge 3 ] && break; sleep 2
done
[ $ok -ge 3 ] || stop "connexion USB instable avec TWRP : rebranche le cable et relance"
echo "TWRP : $V"
echo "noyau : $(adb shell cat /proc/version </dev/null)"
echo "super_partition : $(adb shell cat /proc/cmdline </dev/null | tr ' ' '\n' | grep super_partition)"
adb shell 'ls -l /dev/block/by-name/ | grep -E " (system|vendor|cust|super|product|userdata) "' </dev/null
case "$V" in *dynamic*) ;; *) stop "ce n'est pas le TWRP dynamic";; esac
B="$D/sauvegarde_$(date +%Y%m%d_%H%M%S)"; mkdir "$B" || stop "dossier de sauvegarde"
for p in persist modemst1 modemst2 fsg fsc mdm1m9kefs1 mdm1m9kefs2 mdm1m9kefs3 mdm1m9kefsc boot dtbo vbmeta recovery; do
  adb exec-out "cat /dev/block/by-name/$p" </dev/null > "$B/$p.img"
  R=$(adb shell "sha256sum /dev/block/by-name/$p" </dev/null | awk '{print $1}')
  L=$(shasum -a 256 "$B/$p.img" | awk '{print $1}')
  [ -s "$B/$p.img" ] && [ ${#R} -eq 64 ] && [ "$R" = "$L" ] || stop "copie de $p non conforme"
  echo "OK $p $(wc -c < "$B/$p.img") octets"
done
for d in sda sde; do adb exec-out "dd if=/dev/block/$d bs=4096 count=6 2>/dev/null" </dev/null > "$B/gpt_$d.img"
  [ "$(wc -c < "$B/gpt_$d.img" | tr -d ' ')" = 24576 ] || stop "table $d non conforme"; echo "OK table $d"; done
echo "TERMINE : sauvegarde complete et verifiee dans $B"
sleep 1
