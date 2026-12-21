#!/bin/bash
# noVNC (web desktop) on 127.0.0.1; the gateway serves it at /desktop after its own sign-in.
. /usr/local/lib/full-computer/common.sh
web=/usr/share/novnc; [ -d "$web" ] || web="$FC_LIB/novnc"
exec websockify --web "$web" "127.0.0.1:$FC_NOVNC_PORT" "127.0.0.1:$FC_VNC_PORT"
