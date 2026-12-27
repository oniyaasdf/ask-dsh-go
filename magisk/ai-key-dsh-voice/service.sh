#!/system/bin/sh
# Watch the Xiaomi Mi 9 gpio-keys device for the AI button (KEY_MACRO_RECORD_STOP, key 689)
# and launch DSH Go.
MODDIR=${0%/*}

(
  sleep 25
  EVDEV=""
  while [ -z "$EVDEV" ]; do
    for d in /dev/input/event*; do
      if getevent -pl "$d" 2>/dev/null | grep -q 'KEY_MACRO_RECORD_ST'; then
        EVDEV="$d"
        break
      fi
    done
    [ -z "$EVDEV" ] && sleep 5
  done
  log -t DSHGoAIKey "watching $EVDEV"
  while true; do
    getevent -l "$EVDEV" 2>/dev/null | while read -r line; do
      case "$line" in
        *KEY_MACRO_RECORD_ST*DOWN*)
          if ! am start -a io.github.ccch1mneyyy.dsh_app.action.VOICE_INPUT -n io.github.ccch1mneyyy.dsh_app/.shortcuts.EntryActivity >/dev/null 2>&1; then
            am start -n io.github.ccch1mneyyy.dsh_app/.LauncherMist >/dev/null 2>&1
          fi
          ;;
      esac
    done
    sleep 2
  done
) &
