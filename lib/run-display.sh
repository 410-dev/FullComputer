#!/bin/bash
# The screen: a TigerVNC X server (Xvnc) on $FC_DISPLAY, reachable as VNC only from this computer (noVNC, through the
# gateway's signed-in /desktop route). Runs as the desktop user.
. /usr/local/lib/full-computer/common.sh
rm -f "/tmp/.X${FC_DISPLAY#:}-lock" "/tmp/.X11-unix/X${FC_DISPLAY#:}" 2>/dev/null || true
exec Xvnc "$FC_DISPLAY" -geometry "$FC_SCREEN" -depth 24 -rfbport "$FC_VNC_PORT" -localhost -interface 127.0.0.1 \
  -SecurityTypes None -AlwaysShared -AcceptSetDesktopSize=0 -ac -nolisten tcp -desktop "Full Computer"
