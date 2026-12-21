#!/bin/bash
# Optional Cloudflare Tunnel to the public listener. Map the tunnel's public hostname to http://localhost:7335.
. /usr/local/lib/full-computer/common.sh
token="$(printf '%s' "${CLOUDFLARE_TUNNEL_TOKEN:-}" | grep -oE 'eyJ[A-Za-z0-9_=-]{20,}' | head -n1 || true)"
if [ -z "$token" ]; then echo "no CLOUDFLARE_TUNNEL_TOKEN; tunnel off"; exec sleep infinity; fi
exec cloudflared tunnel --no-autoupdate run --token "$token"
