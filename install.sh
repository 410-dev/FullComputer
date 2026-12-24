#!/bin/bash
# Full Computer installer: a desktop computer (XFCE on a virtual screen) with Google Chrome, the NoHeadless browser
# bridge and the NeuralNetUI virtual computer server, on Ubuntu/Debian (amd64 or arm64).
#
#   LXC / VM / bare metal (systemd):   sudo ./install.sh [--public-url https://computer.example.com] [--tunnel-token TOKEN]
#   Docker image (used by Dockerfile): ./install.sh --container --prebuilt DIR --vm-source URL
#
# Run from a checkout of the FullComputer repository (git clone --recursive …). Options:
#   --container          install for a container (supervisord), don't touch systemd
#   --prebuilt DIR       use a built NoHeadless (DIR/nohead.mjs, DIR/extension/) instead of building ./NoHeadlessMCP
#   --vm-source PATH|URL neuralnetui_vm.py to install (default: ../neuralnetui_vm.py when this repository sits inside
#                        NeuralNetUI's vm-agent/, else NeuralNetUI on GitHub)
#   --public-url URL     public HTTPS address (Cloudflare Tunnel / Tailscale Funnel) for OAuth clients
#   --tunnel-token TOK   Cloudflare Tunnel token (or the whole "cloudflared service install …" text)
#   --port N             gateway port (default 7333)   --screen WxH   screen size (default 1440x900)
#   --no-start           install but don't start the services
#   --deps-only / --skip-deps   only the system packages, Chrome, Node.js and cloudflared / everything but those
#                        (the Dockerfile caches them in their own layer)
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
DEPS=1 APP=1 CONTAINER=0 PREBUILT="" VM_SOURCE="" PUBLIC_URL="" TUNNEL_TOKEN="" PORT="" SCREEN="" START=1
DEFAULT_VM_URL="https://raw.githubusercontent.com/410-dev/NeuralNetUI/2.0-devel/vm-agent/neuralnetui_vm.py"
while [ $# -gt 0 ]; do
  case "$1" in
    --container) CONTAINER=1 ;;
    --prebuilt) PREBUILT="$2"; shift ;;
    --vm-source) VM_SOURCE="$2"; shift ;;
    --public-url) PUBLIC_URL="$2"; shift ;;
    --tunnel-token) TUNNEL_TOKEN="$2"; shift ;;
    --port) PORT="$2"; shift ;;
    --screen) SCREEN="$2"; shift ;;
    --no-start) START=0 ;;
    --deps-only) APP=0 ;;
    --skip-deps) DEPS=0 ;;
    -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done
[ "$(id -u)" = 0 ] || { echo "run as root (sudo)" >&2; exit 1; }
command -v apt-get >/dev/null || { echo "needs a Debian/Ubuntu system (apt)" >&2; exit 1; }
say() { printf '\n==> %s\n' "$*"; }

case "$(dpkg --print-architecture)" in
  amd64) ARCH=amd64 NODE_ARCH=x64 ;;
  arm64) ARCH=arm64 NODE_ARCH=arm64 ;;
  *) echo "unsupported architecture $(dpkg --print-architecture) (amd64 or arm64)" >&2; exit 1 ;;
esac
export DEBIAN_FRONTEND=noninteractive
LIB=/usr/local/lib/full-computer

if [ "$DEPS" = 1 ]; then
say "System packages"
apt-get update -qq
packages=(ca-certificates curl gnupg python3 sudo procps less nano git unzip xz-utils util-linux passwd locales tzdata
  tigervnc-standalone-server tigervnc-tools xfce4 xfce4-terminal thunar mousepad dbus-x11 x11-xserver-utils x11-utils
  at-spi2-core xdotool imagemagick fonts-noto-core fonts-noto-cjk fonts-noto-color-emoji fonts-liberation novnc websockify ffmpeg)
[ "$CONTAINER" = 1 ] && packages+=(supervisor)
apt-get install -y -qq --no-install-recommends "${packages[@]}"
# a computer nobody sits at should not lock its screen
apt-get purge -y -qq xfce4-screensaver light-locker >/dev/null 2>&1 || true

say "Google Chrome"
if ! command -v google-chrome >/dev/null; then
  curl -fsSL "https://dl.google.com/linux/direct/google-chrome-stable_current_${ARCH}.deb" -o /tmp/chrome.deb
  apt-get install -y -qq /tmp/chrome.deb
  rm -f /tmp/chrome.deb
fi
google-chrome --version

say "Node.js"
# the official build (with npm) unless a Node.js 22+ is there and npm is not needed (prebuilt) or present
if ! command -v node >/dev/null || [ "$(node -p 'process.versions.node.split(".")[0]')" -lt 22 ] || { [ -z "$PREBUILT" ] && ! command -v npm >/dev/null; }; then
  version="$(curl -fsSL https://nodejs.org/dist/index.json | python3 -c 'import json,sys; print(next(r["version"] for r in json.load(sys.stdin) if r["version"].startswith("v24.")))')"
  curl -fsSL "https://nodejs.org/dist/${version}/node-${version}-linux-${NODE_ARCH}.tar.xz" | tar -xJ -C /usr/local --strip-components=1 --exclude='*.md' --exclude=LICENSE
fi
node --version

say "Cloudflare Tunnel client"
if ! command -v cloudflared >/dev/null; then
  curl -fsSL "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${ARCH}" -o /usr/local/bin/cloudflared
  chmod 755 /usr/local/bin/cloudflared
fi
say "agent-desktop (apps by element, through the accessibility tree)"
# a fixed release, checked against its published SHA-256; to update, change the version and both sums (checksums.txt)
AD_VERSION=1.4.1
case "$ARCH" in
  amd64) AD_TARGET=x86_64-unknown-linux-gnu AD_SHA256=c23fe4e4bcc59dc3775482a623c73c7984c62b2f8dd0ffdec0a92e6bebff6605 ;;
  arm64) AD_TARGET=aarch64-unknown-linux-gnu AD_SHA256=f249f9fe0ed4018eca51803b10d59a97daf9187c18c86d6b7d395b39f7dadc06 ;;
esac
if ! agent-desktop version 2>/dev/null | grep -q "\"version\":\"$AD_VERSION\""; then
  curl -fsSL "https://github.com/vercel-labs/agent-desktop/releases/download/v${AD_VERSION}/agent-desktop-v${AD_VERSION}-${AD_TARGET}.tar.gz" -o /tmp/agent-desktop.tar.gz
  echo "$AD_SHA256  /tmp/agent-desktop.tar.gz" | sha256sum -c --quiet
  # its clipboard helper has to stay beside the binary
  install -d /opt/agent-desktop && tar -xzf /tmp/agent-desktop.tar.gz -C /opt/agent-desktop --no-same-owner
  ln -sf /opt/agent-desktop/agent-desktop /usr/local/bin/agent-desktop
  rm -f /tmp/agent-desktop.tar.gz
fi
agent-desktop version
[ "$CONTAINER" = 1 ] && apt-get clean && rm -rf /var/lib/apt/lists/*
fi
[ "$APP" = 1 ] || exit 0

say "NoHeadless"
install -d "$LIB" "$LIB/nohead"
if [ -z "$PREBUILT" ]; then
  [ -f "$HERE/NoHeadlessMCP/package.json" ] || { echo "NoHeadlessMCP is missing: git submodule update --init" >&2; exit 1; }
  command -v pnpm >/dev/null || npm i -g pnpm@12 >/dev/null
  (cd "$HERE/NoHeadlessMCP" && pnpm install --frozen-lockfile && pnpm --filter @nohead/host --filter @nohead/extension run build)
  PREBUILT="$(mktemp -d)"
  cp "$HERE/NoHeadlessMCP/packages/host/dist/nohead.mjs" "$PREBUILT/"
  cp -r "$HERE/NoHeadlessMCP/packages/extension/dist/chrome" "$PREBUILT/extension"
fi
install -m 755 "$PREBUILT/nohead.mjs" "$LIB/nohead/nohead.mjs"
rm -rf "$LIB/extension" && cp -r "$PREBUILT/extension" "$LIB/extension"

say "NeuralNetUI virtual computer server"
if [ -z "$VM_SOURCE" ]; then
  if [ -f "$HERE/../neuralnetui_vm.py" ]; then VM_SOURCE="$HERE/../neuralnetui_vm.py"; else VM_SOURCE="$DEFAULT_VM_URL"; fi
fi
case "$VM_SOURCE" in
  http://*|https://*) curl -fsSL "$VM_SOURCE" -o "$LIB/neuralnetui_vm.py" ;;
  *) install -m 644 "$VM_SOURCE" "$LIB/neuralnetui_vm.py" ;;
esac
python3 "$LIB/neuralnetui_vm.py" --help >/dev/null
grep -q 'NNUI_VM_BROWSER' "$LIB/neuralnetui_vm.py" || { echo "this neuralnetui_vm.py is too old (needs 1.2.0+ with NNUI_VM_BROWSER)" >&2; exit 1; }


say "Full Computer"
for f in "$HERE"/lib/*; do install -m 755 "$f" "$LIB/$(basename "$f")"; done
chmod 644 "$LIB/common.sh" "$LIB/pack-crx.mjs"
install -d /var/log/full-computer /etc/full-computer
# XFCE defaults for the desktop user: the stock panel without the first-start question, Chrome as the web browser
install -d /etc/xdg/xfce4/xfconf/xfce-perchannel-xml
[ -f /etc/xdg/xfce4/panel/default.xml ] && cp /etc/xdg/xfce4/panel/default.xml /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml
printf 'WebBrowser=google-chrome\nTerminalEmulator=xfce4-terminal\nFileManager=thunar\n' > /etc/xdg/xfce4/helpers.rc
# no screen blanking or power management on a virtual screen
cat > /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-power-manager.xml <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-power-manager" version="1.0"><property name="xfce4-power-manager" type="empty">
  <property name="dpms-enabled" type="bool" value="false"/><property name="blank-on-ac" type="int" value="0"/>
  <property name="lock-screen-suspend-hibernate" type="bool" value="false"/></property></channel>
XML

if [ "$CONTAINER" = 1 ]; then
  install -m 644 "$HERE/services/supervisord.conf" /etc/supervisor/full-computer.conf
  say "Installed for a container (entry point: $LIB/entrypoint.sh)"
  exit 0
fi

# -- systemd (LXC, VM, bare metal)
if [ ! -f /etc/full-computer/env ]; then
  cat > /etc/full-computer/env <<ENV
# Full Computer settings (restart with: systemctl restart full-computer.target)
FC_PORT=${PORT:-7333}
FC_BIND=0.0.0.0
FC_PUBLIC_PORT=7335
FC_PUBLIC_BIND=127.0.0.1
FC_SCREEN=${SCREEN:-1440x900}
# Public HTTPS address(es) for OAuth clients (Claude, ChatGPT), comma-separated
FC_PUBLIC_URLS=${PUBLIC_URL}
# Cloudflare Tunnel token; map the tunnel's hostname to http://localhost:7335
CLOUDFLARE_TUNNEL_TOKEN=${TUNNEL_TOKEN}
ENV
  chmod 600 /etc/full-computer/env
else
  set_env() { grep -q "^$1=" /etc/full-computer/env && sed -i "s#^$1=.*#$1=$2#" /etc/full-computer/env || echo "$1=$2" >> /etc/full-computer/env; }
  [ -n "$PORT" ] && set_env FC_PORT "$PORT"
  [ -n "$SCREEN" ] && set_env FC_SCREEN "$SCREEN"
  [ -n "$PUBLIC_URL" ] && set_env FC_PUBLIC_URLS "$PUBLIC_URL"
  [ -n "$TUNNEL_TOKEN" ] && set_env CLOUDFLARE_TUNNEL_TOKEN "$TUNNEL_TOKEN"
fi
install -m 644 "$HERE"/services/systemd/* /etc/systemd/system/
systemctl daemon-reload
systemctl enable full-computer.target >/dev/null
if [ "$START" = 1 ]; then
  systemctl restart fc-init.service
  systemctl restart full-computer.target
  sleep 3
  systemctl --no-pager --lines=0 status 'fc-*' | grep -E '^(●|  *Active)' || true
fi
say "Done"
# installed from NeuralNetUI, the computer is connected without an address or key: nothing to copy
[ -z "${FC_FROM_NEURALNETUI:-}" ] || exit 0
cat /var/lib/full-computer/README 2>/dev/null || true
journalctl -u fc-init.service --no-pager -n 6 -o cat 2>/dev/null | grep -E 'Admin key|NeuralNetUI' || true
