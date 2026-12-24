#!/bin/bash
# The desktop: an XFCE session on the virtual screen, as the desktop user, with its D-Bus at a fixed address ($FC_BUS).
. /usr/local/lib/full-computer/common.sh
wait_display || exit 1
export HOME="$FC_HOME" USER="$FC_USER" XDG_RUNTIME_DIR="$FC_RUNTIME" DBUS_SESSION_BUS_ADDRESS="$FC_BUS"
mkdir -p "$XDG_RUNTIME_DIR" && chmod 700 "$XDG_RUNTIME_DIR"
rm -f "$XDG_RUNTIME_DIR/bus"
dbus-daemon --session --address="$FC_BUS" --nofork --nopidfile & bus=$!
for _ in $(seq 50); do [ -S "$XDG_RUNTIME_DIR/bus" ] && break; sleep 0.1; done
xfce4-session & session=$!
# the bus ends with the session, also when the service is stopped
trap 'kill "$session" 2>/dev/null' TERM INT
wait "$session"; code=$?
kill "$bus" 2>/dev/null
exit "$code"
