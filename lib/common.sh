# Shared settings for Full Computer's services. Sourced by every run script.
# Values come from the environment (Docker), then /etc/full-computer/env (LXC installs), then these defaults.
# systemd also passes the file (EnvironmentFile) to services that cannot read it
[ -r /etc/full-computer/env ] && . /etc/full-computer/env
FC_LIB=/usr/local/lib/full-computer
FC_DATA=${FC_DATA:-/var/lib/full-computer}
FC_USER=${FC_USER:-computer}
FC_HOME=$(getent passwd "$FC_USER" 2>/dev/null | cut -d: -f6 || true); FC_HOME=${FC_HOME:-/home/$FC_USER}
FC_DISPLAY=${FC_DISPLAY:-:1}
FC_SCREEN=${FC_SCREEN:-1440x900}
FC_BIND=${FC_BIND:-0.0.0.0}            # gateway: MCP (API keys), /vm, /desktop, admin UI
FC_PORT=${FC_PORT:-7333}
FC_PUBLIC_BIND=${FC_PUBLIC_BIND:-0.0.0.0}  # public listener (MCP + OAuth, /vm, /desktop) for Cloudflare Tunnel / Funnel
FC_PUBLIC_PORT=${FC_PUBLIC_PORT:-7335}
FC_VM_PORT=8765 FC_LINK_PORT=7334 FC_VNC_PORT=5900 FC_NOVNC_PORT=6080 FC_EXT_PORT=8766
# the desktop session's runtime folder and D-Bus: a fixed address, so that other services (the virtual computer server's
# shell and desktop_* tools) reach the same session and see its apps through the accessibility bus
FC_RUNTIME="/tmp/runtime-$FC_USER" FC_BUS="unix:path=/tmp/runtime-$FC_USER/bus"
NODE=${NODE:-$(command -v node || echo /usr/local/bin/node)}
NOHEAD="$FC_LIB/nohead/nohead.mjs"
export DISPLAY="$FC_DISPLAY" FC_DATA FC_USER FC_HOME

# Waits until the X display answers (up to ~30 s).
wait_display() {
  for _ in $(seq 150); do [ -e "/tmp/.X11-unix/X${FC_DISPLAY#:}" ] && return 0; sleep 0.2; done
  echo "display $FC_DISPLAY did not come up" >&2; return 1
}
