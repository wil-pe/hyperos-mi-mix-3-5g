#!/bin/bash
# Mise a jour : camera avant, slider. Tes donnees ne sont PAS effacees.
# Ecrit : 2 petites zones de product (appli photo) + mi_ext + vendor. Retour arriere : bash 24-maj.sh --retour (appli photo et mi_ext)
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; I="$D/hyperos"; IMG="$D/twrp-3.7.1_12-dynamic-andromeda.img"
stop(){ echo; echo "ARRET : $1"; exit 1; }
st(){ adb devices | awk 'NR>1&&NF>=2{print $2; exit}'; }
fb(){ fastboot devices | awk 'NF{print $2; exit}'; }
sha(){ shasum -a 256 "$1" | cut -c1-64; }
veut(){ awk -v n="$1" '$2==n{print $1}' "$I/empreintes.txt"; }
if [ "$1" = --retour ]; then V=origine; O=nouveau; M=mi_ext_origine; else V=nouveau; O=origine; M=mi_ext; fi
[ "$(sha "$I/$M.img")" = "$(veut $M)" ] || stop "$M abime sur le Mac"
[ "$(sha "$I/vendor.img")" = "$(veut vendor)" ] || stop "vendor abime sur le Mac"
while read -r n pos nb ho hn hv; do [ $V = nouveau ] && h=$hn || h=$ho; [ "$(sha "$I/camera${n}_$V.bin")" = "$h" ] || stop "camera$n abime sur le Mac"; done < "$I/camera.txt"
if [ "$(st)" != recovery ]; then
  if [ -z "$(fb)" ]; then
    if [ "$(st)" = device ]; then adb reboot bootloader </dev/null; else echo "Passe en fastboot : Volume bas + Power. J'attends 2 minutes..."; fi
    for i in $(seq 60); do [ -n "$(fb)" ] && break; sleep 2; done
  fi
  fastboot getvar product 2>&1 </dev/null | grep -q andromeda || stop "ce n'est pas un andromeda en fastboot"
  fastboot boot "$IMG" </dev/null || stop "TWRP refuse de demarrer"
fi
k=0; for i in $(seq 90); do [ "$(st)" = recovery ] && k=$((k+1)) || k=0; [ $k -ge 3 ] && break; sleep 2; done; [ $k -ge 3 ] || stop "TWRP non detecte"
adb shell getprop ro.twrp.version </dev/null | grep -q dynamic || stop "ce n'est pas le TWRP dynamic"
adb shell 'ls /dev/block/by-name/' </dev/null | grep -q mdm1m9kefs1 || stop "modele non reconnu"
adb shell 'for m in $(mount | grep /dev/block/mapper/ | cut -d" " -f3); do umount $m; done; for v in product mi_ext vendor; do blockdev --setrw /dev/block/mapper/$v; done; true' </dev/null >/dev/null 2>&1
P=/dev/block/mapper/product; X=/dev/block/mapper/mi_ext
lu(){ adb shell "dd if=$P bs=4096 skip=$1 count=$2 2>/dev/null | sha256sum" </dev/null | cut -c1-64; }
# controle complet AVANT toute ecriture
while read -r n pos nb ho hn hv <&3; do c=$(lu $pos $nb); [ "$c" = "$ho" ] || [ "$c" = "$hn" ] || [ "$c" = "$hv" ] || stop "zone camera$n inattendue sur le telephone, rien n'a ete ecrit. Ecris a Claude"; done 3< "$I/camera.txt"
N=$(wc -c < "$I/$M.img" | tr -d ' '); T=$(adb shell "blockdev --getsize64 $X" </dev/null | tr -dc 0-9); [ -n "$T" ] && [ "$T" -ge "$N" ] || stop "partition mi_ext indisponible ($T / $N), rien n'a ete ecrit"
SE=/dev/block/mapper/vendor; SN=$(wc -c < "$I/vendor.img" | tr -d ' '); T=$(adb shell "blockdev --getsize64 $SE" </dev/null | tr -dc 0-9); [ -n "$T" ] && [ "$T" -ge "$SN" ] || stop "partition vendor indisponible ($T / $SN), rien n'a ete ecrit"
while read -r n pos nb ho hn hv <&3; do [ $V = nouveau ] && h=$hn || h=$ho; ok=
  for e in 1 2 3; do [ "$(lu $pos $nb)" = "$h" ] && { ok=1; break; }
    adb push "$I/camera${n}_$V.bin" /tmp/c.bin </dev/null >/dev/null && adb shell "dd if=/tmp/c.bin of=$P bs=4096 seek=$pos conv=notrunc 2>/dev/null; sync; rm /tmp/c.bin" </dev/null; done
  [ -n "$ok" ] || [ "$(lu $pos $nb)" = "$h" ] || stop "camera$n mal ecrit. NE REDEMARRE PAS et ecris a Claude"; echo "camera$n : ecrit et verifie"; done 3< "$I/camera.txt"
lx(){ adb shell "head -c $N $X | sha256sum" </dev/null | cut -c1-64; }
for e in 1 2 3; do [ "$(lx)" = "$(veut $M)" ] && break; adb push "$I/$M.img" /tmp/m.img </dev/null >/dev/null && adb shell "cat /tmp/m.img > $X; sync; rm /tmp/m.img" </dev/null; done
[ "$(lx)" = "$(veut $M)" ] || stop "mi_ext mal ecrit. NE REDEMARRE PAS et ecris a Claude"; echo "mi_ext : ecrit et verifie"
ls_(){ adb shell "head -c $SN $SE | sha256sum" </dev/null | cut -c1-64; }
for e in 1 2 3; do [ "$(ls_)" = "$(veut vendor)" ] && break; echo "Ecriture de vendor (535 Mo), essai $e..."; adb exec-in "cat > $SE" < "$I/vendor.img"; adb shell sync </dev/null; done
[ "$(ls_)" = "$(veut vendor)" ] || stop "vendor mal ecrit. NE REDEMARRE PAS et ecris a Claude"; echo "vendor : ecrit et verifie"
echo; echo "TERMINE ($V). Sur le telephone : Reboot > System. Pas de Format Data."
