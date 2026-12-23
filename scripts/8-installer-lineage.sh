#!/bin/bash
# Installe LineageOS 23 sur le Mi MIX 3 5G. EFFACE MIUI et toutes les donnees du telephone.
# N'ecrit ni le bootloader, ni la table de partitions, ni les partitions modem/IMEI.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"; IMG="$D/twrp-3.7.1_12-dynamic-andromeda.img"; Z="$D/lineage-23.zip"
stop(){ echo; echo "ARRET : $1"; exit 1; }
st(){ adb devices | awk 'NR>1&&NF>=2{print $2; exit}'; }
fb(){ fastboot devices | awk 'NF{print $2; exit}'; }
attend(){ ok=0; for i in $(seq 90); do [ "$(st)" = "$1" ] && ok=$((ok+1)) || ok=0; [ $ok -ge 3 ] && return 0; sleep 2; done; return 1; }
[ "$(wc -c < "$Z" | tr -d ' ')" = 1425077155 ] || stop "la ROM n'a pas la bonne taille"
[ "$(shasum -a 256 "$IMG" | cut -c1-64)" = a59cad1b9107f83bebdcdbfdab8037b8f9a7933e61ef7fd39707d9caa32cc60a ] || stop "image TWRP inattendue"
for f in sauvegarde_20261222_000744/persist.img sauvegarde_20261222_000744/modemst1.img secours_miui_20261222_003158/system.img; do [ -s "$D/$f" ] || stop "sauvegarde manquante : $f"; done
echo "Cette installation EFFACE MIUI et TOUTES les donnees du telephone."
printf "Tape EFFACER pour continuer : "; read -r R; [ "$(printf %s "$R" | tr -d ' ' | tr a-z A-Z)" = EFFACER ] || stop "annule, rien n'a change"
nettoie(){ adb shell 'rm -f /cache/recovery/openrecoveryscript /data/cache/recovery/openrecoveryscript /tmp/openrecoveryscript; sync' </dev/null; }
S=$(st)
[ "$S" = sideload ] && stop "TWRP est bloque en sideload : appuie sur Cancel, ou passe en fastboot (Volume bas + Power), puis relance"
# toujours repartir d'un TWRP neuf, sans commande en attente
if [ -z "$(fb)" ]; then
  [ "$S" = device ] || [ "$S" = recovery ] || stop "telephone non detecte ou non autorise (etat : ${S:-aucun})"
  [ "$S" = recovery ] && nettoie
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
if [ "$(adb shell getprop ro.product.device </dev/null | tr -d '\r')" != andromeda ]; then
  echo "HyperOS est installe : je retire sa table de partitions dynamiques pour que LineageOS accepte de s'installer..."
  adb shell 'for m in $(mount | grep /dev/block/mapper/ | cut -d" " -f3); do umount $m; done; dd if=/dev/zero of=/dev/block/by-name/system bs=1048576 count=1; sync' </dev/null >/dev/null 2>&1
  nettoie; adb reboot bootloader </dev/null; for i in $(seq 40); do [ -n "$(fb)" ] && break; sleep 2; done
  fastboot boot "$IMG" </dev/null || stop "TWRP refuse de demarrer, relance le script"
  attend recovery || stop "TWRP non detecte, relance le script"
  [ "$(adb shell getprop ro.product.device </dev/null | tr -d '\r')" = andromeda ] || stop "nom d'appareil toujours incorrect : ecris a Claude"
fi
B=$(adb shell cat /sys/class/power_supply/battery/capacity </dev/null 2>/dev/null | tr -dc 0-9); echo "Batterie : ${B:-inconnue} %"
[ -z "$B" ] || [ "$B" -ge 50 ] || stop "charge le telephone au-dessus de 50 %"
echo; echo "SUR LE TELEPHONE : Cancel si mot de passe, puis Wipe > Format Data > tape yes."
echo "Verifie que le telephone est au menu principal de TWRP. NE REDEMARRE PAS."
printf "Puis tape OK : "; read -r R; [ "$(printf %s "$R" | tr -d ' ' | tr a-z A-Z)" = OK ] || stop "arrete avant l'installation"
attend recovery || stop "TWRP non detecte"
X=/data/media/0/lineage-23.zip
adb shell 'mount | grep " /data " ' </dev/null | grep -qE 'ext4|f2fs' || stop "/data n'est pas accessible : refais Format Data dans TWRP, puis relance"
LH=$(shasum -a 256 "$Z" | awk '{print $1}'); RH=$(adb shell sha256sum $X </dev/null 2>/dev/null | awk '{print $1}')
if [ "$RH" != "$LH" ]; then
  echo "Copie de LineageOS sur le telephone (1,4 Go)..."
  adb shell 'mkdir -p /data/media/0' </dev/null
  adb push "$Z" $X </dev/null || stop "copie impossible : refais Format Data dans TWRP, puis relance"
  RH=$(adb shell sha256sum $X </dev/null | awk '{print $1}')
fi
[ ${#RH} -eq 64 ] && [ "$RH" = "$LH" ] || stop "la copie n'est pas identique, relance le script"
echo "Copie verifiee. Installation en cours (5 a 20 minutes), ne touche a rien."
nettoie
# premiere installation : aucun systeme dynamique a demonter, on desactive cette etape de TWRP
adb shell twrp set tw_unmount_system 0 </dev/null
nettoie
O="$D/installation-sortie.txt"; adb shell twrp install $X </dev/null 2>&1 | tee "$O"
attend recovery || stop "TWRP ne repond plus : ne redemarre pas, ecris a Claude"
if grep -q "Failed unmounting System" "$O"; then
  echo "TWRP refuse encore : lancement direct de l'installateur contenu dans la ROM (5 a 20 minutes)."
  adb shell "cd /tmp && rm -rf inst && mkdir inst && unzip -o $X META-INF/com/google/android/update-binary -d inst && chmod 755 inst/META-INF/com/google/android/update-binary && inst/META-INF/com/google/android/update-binary 3 1 $X; echo CODE=\$?" </dev/null 2>&1 | tee "$O"
  tr -d '\r' < "$O" | grep -qx "CODE=0" || stop "l'installation directe a echoue. NE REDEMARRE PAS et ecris a Claude"
  attend recovery || stop "TWRP ne repond plus : ne redemarre pas, ecris a Claude"
fi
L="$D/installation-lineage.log"; adb pull /tmp/recovery.log "$L" >/dev/null </dev/null || stop "log introuvable : ne redemarre pas, ecris a Claude"
cat "$L" "$O" | grep -aq "Patching system_ext image" || stop "l'installation n'est pas allee au bout. NE REDEMARRE PAS et ecris a Claude"
H=$(adb shell sha256sum /dev/block/by-name/boot </dev/null | awk '{print $1}')
if grep -aqE 'Updater process ended with ERROR|script aborted|Error installing zip|E1001|E2001' "$O"; then stop "l'installation a echoue. NE REDEMARRE PAS et ecris a Claude (log : installation-lineage.log)"; fi
[ "$H" = 57cb0361671b988500242a5921efd8e24e72ccbcb790fce6a026462fbdc299d6 ] || stop "le demarrage LineageOS n'est pas en place. NE REDEMARRE PAS et ecris a Claude"
echo; echo "TERMINE : installation reussie. Sur le telephone : Reboot > System."
