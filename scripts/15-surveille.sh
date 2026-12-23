#!/bin/bash
# Surveille le demarrage d'HyperOS, puis capture les journaux et l'ecran. Ne modifie pas le telephone.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
D="$(cd "$(dirname "$0")" && pwd)"
q(){ # commande avec limite de 8 s
  T=$(mktemp); ( adb shell "$1" </dev/null >"$T" 2>/dev/null ) & p=$!
  for i in $(seq 16); do kill -0 $p 2>/dev/null || break; sleep 0.5; done; kill $p 2>/dev/null; wait $p 2>/dev/null; tr -d '\r' < "$T"; rm -f "$T"; }
echo "Je surveille le demarrage (5 minutes maximum). Laisse le telephone branche."
FIN=non; PREC=""; RELANCES=0; MAX=300; DEB=$(date +%s)
while :; do
  E=$(( $(date +%s) - DEB )); [ $E -ge $MAX ] && break
  S=$(adb devices | awk 'NR>1&&NF>=2{print $2; exit}')
  if [ "$S" = device ]; then
    R=$(q 'echo "up=$(cut -d. -f1 /proc/uptime) fini=$(getprop sys.boot_completed) ss=$(pidof system_server) nb=$(service list 2>/dev/null | head -1 | tr -dc 0-9)"')
    UP=$(echo "$R" | sed -n 's/.*up=\([0-9]*\).*/\1/p'); SS=$(echo "$R" | sed -n 's/.*ss=\([0-9]*\).*/\1/p'); NB=$(echo "$R" | sed -n 's/.*nb=\([0-9]*\).*/\1/p')
    [ -n "$SS" ] && [ -n "$PREC" ] && [ "$SS" != "$PREC" ] && RELANCES=$((RELANCES+1)); [ -n "$SS" ] && PREC=$SS
    echo "  allume depuis ${UP:-?} s | services : ${NB:-?} | relances de l'interface : $RELANCES"
    echo "$R" | grep -q "fini=1" && { FIN=oui; break; }
    [ $RELANCES -ge 3 ] && break
  else echo "  telephone : ${S:-pas encore visible}"; fi
  sleep 8
done
[ $FIN = oui ] && { echo "DEMARRAGE COMPLET annonce par Android !"; sleep 15; }
bash "$D/14-direct.sh" || exit 1
J=$(ls -dt "$D"/direct_* | head -1)
( adb exec-out screencap -p </dev/null > "$J/ecran.png" 2>/dev/null ) & p=$!; for i in $(seq 15); do kill -0 $p 2>/dev/null || break; sleep 1; done; kill $p 2>/dev/null
echo "fini=$FIN relances=$RELANCES" > "$J/resume.txt"
echo "SURVEILLANCE TERMINEE. Demarrage complet : $FIN"
