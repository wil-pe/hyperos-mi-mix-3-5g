#!/bin/bash
# Vide VRAIMENT les donnees du telephone (restes de LineageOS), puis verifie.
# Touche seulement userdata + metadata (cles de chiffrement des donnees). Ni systeme, ni bootloader, ni modem, ni IMEI.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; IMG="$D/twrp-3.7.1_12-dynamic-andromeda.img"
stop(){ echo; echo "ARRET : $1"; exit 1; }
st(){ adb devices | awk 'NR>1&&NF>=2{print $2; exit}'; }
fb(){ fastboot devices | awk 'NF{print $2; exit}'; }
lire(){ printf "%s" "$1"; read -r R; [ "$(printf %s "$R" | tr -d ' ' | tr a-z A-Z)" = "$2" ]; }
[ "$(shasum -a 256 "$IMG" | cut -c1-64)" = a59cad1b9107f83bebdcdbfdab8037b8f9a7933e61ef7fd39707d9caa32cc60a ] || stop "image TWRP abimee"
echo "Ce script efface toutes les donnees du telephone (reglages, applis, fichiers). HyperOS reste installe."
lire "Tape EFFACER pour continuer : " EFFACER || stop "annule, rien n'a change"
if [ -z "$(fb)" ]; then
  case "$(st)" in device|recovery) adb reboot bootloader </dev/null;; *) echo "Passe en fastboot : Volume bas + Power. J'attends 2 minutes...";; esac
  for i in $(seq 60); do [ -n "$(fb)" ] && break; sleep 2; done
fi
fastboot getvar product 2>&1 </dev/null | grep -q andromeda || stop "ce n'est pas un andromeda en fastboot"
fastboot erase userdata </dev/null || stop "effacement de userdata refuse. Colle ce message a Claude"
fastboot erase metadata </dev/null || stop "effacement de metadata refuse. Colle ce message a Claude"
fastboot boot "$IMG" </dev/null || stop "TWRP refuse de demarrer"
k=0; for i in $(seq 90); do [ "$(st)" = recovery ] && k=$((k+1)) || k=0; [ $k -ge 3 ] && break; sleep 2; done
[ $k -ge 3 ] || stop "TWRP non detecte"
adb shell getprop ro.twrp.version </dev/null | grep -q dynamic || stop "ce n'est pas le bon TWRP"
AV=$(adb shell 'grep -ciE "unable to (wipe|format)" /tmp/recovery.log' </dev/null | tr -dc 0-9)
echo; echo "SUR LE TELEPHONE : Wipe > Format Data > tape yes > valide. (Cancel si un mot de passe est demande)"
lire "Quand le telephone affiche Successful, tape OK : " OK || stop "arrete. Relance ce script"
sleep 3
AP=$(adb shell 'grep -ciE "unable to (wipe|format)" /tmp/recovery.log' </dev/null | tr -dc 0-9)
T=$(adb shell 'blkid /dev/block/by-name/userdata' </dev/null | tr -d '\r'); R=$(adb shell 'ls -d /data/system /data/app /data/misc/vold 2>/dev/null' </dev/null | tr -d '\r')
adb pull /tmp/recovery.log "$D/format-recovery.log" </dev/null >/dev/null 2>&1
echo "systeme de fichiers : ${T:-inconnu}"
[ "${AP:-0}" -gt "${AV:-0}" ] && stop "le formatage a ECHOUE. Ne redemarre pas, ecris a Claude"
echo "$T" | grep -qE 'TYPE="(f2fs|ext4)"' || stop "pas de systeme de fichiers valide. Ne redemarre pas, ecris a Claude"
[ -z "$R" ] || stop "il reste d'anciennes donnees ($R). Ne redemarre pas, ecris a Claude"
echo; echo "TERMINE : donnees vraiment videes et verifiees. Sur le telephone : Reboot > System."
