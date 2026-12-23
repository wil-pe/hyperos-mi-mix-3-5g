#!/bin/bash
# ESSAI HyperOS 3.1 (Android 16) sur Mi MIX 3 5G. EFFACE LineageOS et les donnees.
# Ecrit : partitions systeme dynamiques + boot. Ne touche ni bootloader, ni modem, ni IMEI, ni table GPT.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; I="$D/hyperos"; IMG="$D/twrp-3.7.1_12-dynamic-andromeda.img"
S="$HOME/Downloads/HOS3HOTFIXDYKSSVAYUUSER/images/super.img"; PO=10485761; PN=3775127552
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
[ -s "$D/lineage-23.zip" ] || stop "garde lineage-23.zip (retour arriere)"
echo "Verification des fichiers sur le Mac (1 a 3 minutes)..."
[ "$(sha < "$I/partitions.zip")" = "$(veut partitions)" ] || stop "partitions.zip abime"
for p in boot system system_ext vendor odm mi_ext product; do [ "$(source_ $p | sha)" = "$(veut $p)" ] || stop "$p abime"; echo "  ok $p"; done
echo "Ceci EFFACE LineageOS et TOUTES les donnees du telephone."
lire "Tape EFFACER pour continuer : " EFFACER || stop "annule, rien n'a change"
E1=$(st)
if [ -z "$(fb)" ]; then
  [ "$E1" = device ] || [ "$E1" = recovery ] || stop "telephone non detecte ou non autorise (etat : ${E1:-aucun})"
  adb reboot bootloader </dev/null; for i in $(seq 40); do [ -n "$(fb)" ] && break; sleep 2; done
fi
fastboot getvar product 2>&1 </dev/null | grep -q andromeda || stop "ce n'est pas un andromeda en fastboot"
fastboot boot "$IMG" </dev/null || stop "TWRP refuse de demarrer"
attend recovery || stop "TWRP non detecte"
adb shell getprop ro.twrp.version </dev/null | grep -q dynamic || stop "ce n'est pas le TWRP dynamic"
# le nom peut etre remplace par celui d'HyperOS : on controle aussi le noyau du TWRP et les partitions propres a ce modele
ID=$(adb shell 'getprop ro.product.device; getprop ro.build.product; getprop ro.product.name; cat /proc/version; ls /dev/block/by-name/' </dev/null 2>/dev/null | tr -d '\r')
if ! echo "$ID" | grep -qi andromeda; then
  echo "$ID" | grep -qi inkypen && echo "$ID" | grep -q mdm1m9kefs1 || stop "modele non reconnu : $(echo "$ID" | head -3 | tr '\n' ' ')"
fi
B=$(adb shell cat /sys/class/power_supply/battery/capacity </dev/null 2>/dev/null | tr -dc 0-9); echo "Batterie : ${B:-inconnue} %"
[ -z "$B" ] || [ "$B" -ge 50 ] || stop "charge le telephone au-dessus de 50 %"
echo; echo "SUR LE TELEPHONE : Cancel si un mot de passe est demande, puis Wipe > Format Data > tape yes."
echo "OBLIGATOIRE cette fois. Reviens au menu principal, sans redemarrer."
lire "Quand c'est fait, tape OK : " OK || stop "arrete avant l'installation, LineageOS est toujours la (donnees effacees si Format fait)"
attend recovery || stop "TWRP non detecte"
echo "Creation des partitions..."
adb shell 'for m in $(mount | grep /dev/block/mapper/ | cut -d" " -f3); do umount $m; done; umount /system_root 2>/dev/null; rm -f /cache/hos_*; true' </dev/null >/dev/null 2>&1
adb push "$I/partitions.zip" /tmp/partitions.zip </dev/null >/dev/null || stop "copie de partitions.zip"
O="$D/hyperos-partitions.txt"
adb shell 'cd /tmp && rm -rf inst && mkdir inst && unzip -o partitions.zip META-INF/com/google/android/update-binary -d inst && chmod 755 inst/META-INF/com/google/android/update-binary && inst/META-INF/com/google/android/update-binary 3 1 /tmp/partitions.zip; echo CODE=$?' </dev/null 2>&1 | tr -d '\r' | tee "$O"
adb pull /tmp/recovery.log "$D/hyperos-recovery.log" </dev/null >/dev/null 2>&1
grep -qx "CODE=0" "$O" || stop "creation des partitions refusee. NE REDEMARRE PAS et ecris a Claude"
for p in system system_ext product vendor odm mi_ext; do
  N=$(taille $p); T=$(adb shell "blockdev --getsize64 /dev/block/mapper/$p" </dev/null | tr -dc 0-9)
  [ -n "$T" ] && [ "$T" -ge "$N" ] || stop "partition $p absente ou trop petite ($T / $N). NE REDEMARRE PAS et ecris a Claude"
done
lu(){ adb shell "head -c $2 $1 | sha256sum" </dev/null | cut -c1-64; }
ecrire(){ # nom, cible
  N=$(taille $1); V=$(veut $1)
  [ "$(lu $2 $N)" = "$V" ] && { echo "$1 : deja en place et verifie"; return 0; }
  for essai in 1 2 3; do
    echo "Ecriture de $1 ($((N/1048576)) Mo), essai $essai..."
    if [ "$N" -lt 60000000 ]; then
      adb push "$I/$1.img" /tmp/$1.img </dev/null >/dev/null && adb shell "cat /tmp/$1.img > $2; sync; rm /tmp/$1.img" </dev/null
    else source_ $1 | adb exec-in "cat > $2"; adb shell sync </dev/null; fi
    [ "$(lu $2 $N)" = "$V" ] && { echo "  verifie"; return 0; }
  done; return 1; }
for p in system system_ext product vendor odm mi_ext; do ecrire $p /dev/block/mapper/$p || stop "$p mal ecrit. NE REDEMARRE PAS et ecris a Claude"; done
ecrire boot /dev/block/by-name/boot || stop "boot mal ecrit. NE REDEMARRE PAS et ecris a Claude"
echo; echo "TERMINE : HyperOS est ecrit et verifie. Sur le telephone : Reboot > System."
