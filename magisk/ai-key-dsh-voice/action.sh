#!/system/bin/sh
# Launch DSH Go's own voice input shortcut as root (also available from Magisk manager).
am start -a io.github.ccch1mneyyy.dsh_app.action.VOICE_INPUT -n io.github.ccch1mneyyy.dsh_app/.shortcuts.EntryActivity
log -t DSHGoAIKey "voice shortcut action exit=$?"
