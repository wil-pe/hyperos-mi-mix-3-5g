#!/bin/bash
# HyperOS 4 (Android 17, BETA) par-dessus HyperOS 3.1 sur Mi MIX 3 5G, SANS effacer les donnees.
# Ecrit : partitions systeme dynamiques + boot. Ne touche ni bootloader, ni modem, ni IMEI, ni table GPT, ni donnees.
# Retour a la 3.1 : bash 40-hyperos4.sh --retour  (si HyperOS 4 a deja demarre, il faudra sans doute vider les donnees ensuite)
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; IMG="$D/twrp-3.7.1_12-dynamic-andromeda.img"; DL="$HOME/Downloads"
if [ "$1" = --retour ]; then NOM="HyperOS 3.1"; MOT=RETOUR; I="$D/hyperos"; S="$DL/HOS3HOTFIXDYKSSVAYUUSER/images/super.img"; PO=10485761; PN=3775127552
else NOM="HyperOS 4"; MOT=HYPEROS4; I="$D/hyperos4"; S="$DL/vvv3BETA-vayubhima-HyperOS4/images/super.img"; PO=8388609; PN=3138686976; fi
stop(){ echo; echo "ARRET : $1"; exit 1; }
st(){ adb devices | awk 'NR>1&&NF>=2{print $2; exit}'; }
fb(){ fastboot devices | awk 'NF{print $2; exit}'; }
attend(){ ok=0; for i in $(seq 90); do [ "$(st)" = "$1" ] && ok=$((ok+1)) || ok=0; [ $ok -ge 3 ] && return 0; sleep 2; done; return 1; }
lire(){ printf "%s" "$1"; read -r R; [ "$(printf %s "$R" | tr -d ' ' | tr a-z A-Z)" = "$2" ]; }
source_(){ if [ "$1" = product ]; then tail -c +$PO "$S" | head -c $PN; else cat "$I/$1.img"; fi; }
taille(){ if [ "$1" = product ]; then echo $PN; else wc -c < "$I/$1.img" | tr -d ' '; fi; }
sha(){ shasum -a 256 | cut -c1-64; }
veut(){ awk -v n="$1" '$2==n{print $1}' "$I/empreintes.txt"; }
[ -s "$S" ] || stop "super.img introuvable : $S"
[ "$(sha < "$IMG")" = a59cad1b9107f83bebdcdbfdab8037b8f9a7933e61ef7fd39707d9caa32cc60a ] || stop "image TWRP abimee"
if [ "$MOT" = HYPEROS4 ]; then # le chemin de retour doit exister AVANT de partir
  [ -s "$DL/HOS3HOTFIXDYKSSVAYUUSER/images/super.img" ] && [ -s "$D/hyperos/system.img" ] && [ -s "$D/hyperos/partitions.zip" ] || stop "les fichiers de la 3.1 manquent : pas de retour possible"
fi
echo "Verification des fichiers sur le Mac (1 a 3 minutes)..."
[ "$(sha < "$I/partitions.zip")" = "$(veut partitions)" ] || stop "partitions.zip abime"
for p in boot system system_ext vendor odm mi_ext product; do [ "$(source_ $p | sha)" = "$(veut $p)" ] || stop "$p abime"; echo "  ok $p"; done
echo; echo "Installation de $NOM. Tes donnees ne sont pas effacees par ce script, mais il n'y a PAS de sauvegarde."
[ "$MOT" = HYPEROS4 ] && echo "BETA chinoise. Une fois HyperOS 4 demarre, revenir a la 3.1 demandera sans doute d'effacer les donnees."
lire "Tape $MOT pour continuer : " $MOT || stop "annule, rien n'a change"
E1=$(st)
if [ "$E1" != recovery ]; then
  if [ -z "$(fb)" ]; then
    if [ "$E1" = device ]; then adb reboot bootloader </dev/null; else echo "Passe en fastboot : Volume bas + Marche. J'attends 2 minutes..."; fi
    for i in $(seq 60); do [ -n "$(fb)" ] && break; sleep 2; done
  fi
  fastboot getvar product 2>&1 </dev/null | grep -q andromeda || stop "ce n'est pas un andromeda en fastboot"
  fastboot boot "$IMG" </dev/null || stop "TWRP refuse de demarrer"
fi
echo "Si TWRP demande un mot de passe : touche Cancel. Ne fais PAS de Format ni de Wipe."
attend recovery || stop "TWRP non detecte"
adb shell getprop ro.twrp.version </dev/null | grep -q dynamic || stop "ce n'est pas le TWRP dynamic"
ID=$(adb shell 'getprop ro.product.device; getprop ro.build.product; getprop ro.product.name; cat /proc/version; ls /dev/block/by-name/' </dev/null 2>/dev/null | tr -d '\r')
if ! echo "$ID" | grep -qi andromeda; then
  echo "$ID" | grep -qi inkypen && echo "$ID" | grep -q mdm1m9kefs1 || stop "modele non reconnu : $(echo "$ID" | head -3 | tr '\n' ' ')"
fi
B=$(adb shell cat /sys/class/power_supply/battery/capacity </dev/null 2>/dev/null | tr -dc 0-9); echo "Batterie : ${B:-inconnue} %"
[ -z "$B" ] || [ "$B" -ge 50 ] || stop "charge le telephone au-dessus de 50 %"
if [ "$MOT" = HYPEROS4 ] && [ ! -s "$D/metadata_avant_hos4.img" ]; then # petite partition des cles de chiffrement : a garder, ne pas partager
  adb exec-out 'cat /dev/block/by-name/metadata' </dev/null > "$D/metadata_avant_hos4.img" 2>/dev/null
  A=$(adb shell 'sha256sum < /dev/block/by-name/metadata' </dev/null | cut -c1-64); [ "$(sha < "$D/metadata_avant_hos4.img")" = "$A" ] && echo "Copie des cles de chiffrement : ok" || { mv "$D/metadata_avant_hos4.img" "$D/metadata_avant_hos4.incomplet"; stop "copie des cles de chiffrement ratee, rien n'a change"; }
fi
echo "Creation des partitions..."
adb shell 'for m in $(mount | grep /dev/block/mapper/ | grep -v userdata | cut -d" " -f3); do umount $m; done; umount /system_root 2>/dev/null; rm -f /cache/hos_*; true' </dev/null >/dev/null 2>&1
adb push "$I/partitions.zip" /tmp/partitions.zip </dev/null >/dev/null || stop "copie de partitions.zip"
O="$D/partitions_$(date +%H%M%S).txt"
adb shell 'cd /tmp && rm -rf inst && mkdir inst && unzip -o partitions.zip META-INF/com/google/android/update-binary -d inst && chmod 755 inst/META-INF/com/google/android/update-binary && inst/META-INF/com/google/android/update-binary 3 1 /tmp/partitions.zip; echo CODE=$?' </dev/null 2>&1 | tr -d '\r' > "$O"
grep -qx "CODE=0" "$O" || { tail -5 "$O"; stop "creation des partitions refusee. NE REDEMARRE PAS et envoie ceci a Claude : $O"; }
for p in system system_ext product vendor odm mi_ext; do
  N=$(taille $p); T=$(adb shell "blockdev --getsize64 /dev/block/mapper/$p" </dev/null | tr -dc 0-9)
  [ -n "$T" ] && [ "$T" -ge "$N" ] || stop "partition $p absente ou trop petite ($T / $N). NE REDEMARRE PAS et ecris a Claude"
done
lu(){ adb shell "head -c $2 $1 | sha256sum" </dev/null | cut -c1-64; }
ecrire(){ # nom, cible
  N=$(taille $1); V=$(veut $1)
  for essai in 1 2 3; do
    [ "$(lu $2 $N)" = "$V" ] && { echo "  $1 : verifie"; return 0; }
    echo "Ecriture de $1 ($((N/1048576)) Mo), essai $essai..."
    if [ "$N" -lt 60000000 ]; then
      adb push "$I/$1.img" /tmp/$1.img </dev/null >/dev/null && adb shell "cat /tmp/$1.img > $2; sync; rm /tmp/$1.img" </dev/null
    else source_ $1 | adb exec-in "cat > $2"; adb shell sync </dev/null; fi
  done; [ "$(lu $2 $N)" = "$V" ] && { echo "  $1 : verifie"; return 0; }; return 1; }
for p in system system_ext product vendor odm mi_ext; do ecrire $p /dev/block/mapper/$p || stop "$p mal ecrit. NE REDEMARRE PAS : relance ce script"; done
ecrire boot /dev/block/by-name/boot || stop "boot mal ecrit. NE REDEMARRE PAS : relance ce script"
echo; echo "TERMINE : $NOM est ecrit et verifie."
if [ "$MOT" = RETOUR ]; then echo "Lance maintenant : bash 24-maj.sh (appli photo). Si la 3.1 reste sur le logo : bash 19-formater.sh (efface les donnees)."; exit 0; fi
adb reboot </dev/null; echo "Le telephone redemarre. Suivi automatique :"; exec bash "$D/41-suivi.sh"
