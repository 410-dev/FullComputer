#!/bin/bash
# The desktop: an XFCE session on the virtual screen, as the desktop user.
. /usr/local/lib/full-computer/common.sh
wait_display || exit 1
export HOME="$FC_HOME" USER="$FC_USER" XDG_RUNTIME_DIR="/tmp/runtime-$FC_USER"
mkdir -p "$XDG_RUNTIME_DIR" && chmod 700 "$XDG_RUNTIME_DIR"
exec dbus-launch --exit-with-session xfce4-session
