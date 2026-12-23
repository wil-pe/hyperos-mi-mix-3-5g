#!/system/bin/sh
D=""
for i in 1 2 3 4 5 6 7 8 9 10; do
  D=$(getevent -pl 2>/dev/null | while read -r a b c d r; do [ "$a" = add ] && n="$d"; case "$a $b" in 'name: "halls"') echo "$n"; break;; esac; done)
  [ -n "$D" ] && break; sleep 3
done
[ -n "$D" ] || { log -t hos_slider "capteur absent"; exit 1; }
log -t hos_slider "capteur $D"
ouvre(){
  input keyevent KEYCODE_WAKEUP
  A=android.media.action.STILL_IMAGE_CAMERA
  dumpsys window | grep -qE 'mDreamingLockscreen=true|isKeyguardShowing=true' && A=android.media.action.STILL_IMAGE_CAMERA_SECURE
  am start -a $A -n com.android.camera/.Camera --ei android.intent.extras.CAMERA_FACING 1 --ez android.intent.extra.USE_FRONT_CAMERA true
}
ferme(){ dumpsys activity activities | grep -m1 -E 'topResumedActivity|mResumedActivity' | grep -q com.android.camera && input keyevent KEYCODE_HOME; }
while :; do
  L=$(getevent -lc 1 "$D" 2>/dev/null) || { sleep 2; continue; }
  case "$L" in *EV_KEY*0253*DOWN*) K=ouvre;; *EV_KEY*0252*DOWN*) K=ferme;; *) continue;; esac
  log -t hos_slider "$K"
  [ "$(settings get global hos_slider)" = 0 ] || $K >/dev/null 2>&1 &
done
