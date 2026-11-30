#!/bin/sh
# @raycast.schemaVersion 1
# @raycast.title Discord
# @raycast.mode silent
# @raycast.icon 💬

# /Applications/Discord.app only installs updates and then starts the real app,
# but in a way macOS does not list as running, so AeroSpace never manages its
# window. So let it start, quit it, and open the real app bundle directly.
find_pid() { pgrep -f '/discord/app-[^/]*/Discord\.app/Contents/MacOS/Discord$'; }

pid=$(find_pid)
if [ -z "$pid" ]; then
  open -a Discord
  for _ in $(seq 60); do
    pid=$(find_pid) && break
    sleep 1
  done
  [ -n "$pid" ] || exit 1
fi
app=$(ps -o command= -p "$pid" | sed 's|/Contents/MacOS/Discord$||')
if ! /etc/profiles/per-user/"$USER"/bin/aerospace list-apps --format '%{app-bundle-id}' | grep -qx com.hnc.Discord; then
  kill "$pid"
  while kill -0 "$pid" 2>/dev/null; do sleep 0.2; done
fi
open "$app"
