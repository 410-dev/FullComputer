#!/bin/bash
# First-start and every-start setup, as root, before the services: the desktop user, secrets and keys, the packed
# NoHeadless extension, Chrome's policy and native messaging host, and the browser's link to the gateway.
set -euo pipefail
. /usr/local/lib/full-computer/common.sh
umask 022

# -- desktop user (uid 1000) and the gateway's service user
if ! id -u "$FC_USER" >/dev/null 2>&1; then
  # the home folder may already exist on its volume (a new container from an updated image)
  home_flag=-m; [ -d "/home/$FC_USER" ] && home_flag="-M -d /home/$FC_USER"
  if getent passwd 1000 >/dev/null; then useradd $home_flag -s /bin/bash "$FC_USER"; else useradd $home_flag -u 1000 -s /bin/bash "$FC_USER"; fi
fi
id -u fcgateway >/dev/null 2>&1 || useradd -r -M -d "$FC_DATA/gateway" -s /usr/sbin/nologin fcgateway
FC_HOME=$(getent passwd "$FC_USER" | cut -d: -f6)
install -d -o "$FC_USER" -g "$FC_USER" "$FC_HOME" "$FC_HOME/Desktop" "$FC_HOME/Downloads" "$FC_HOME/.config" "$FC_HOME/.config/google-chrome" "$FC_HOME/.nohead"
[ -f "$FC_HOME/.bashrc" ] || cp -r /etc/skel/. "$FC_HOME/" 2>/dev/null || true
chown "$FC_USER:$FC_USER" "$FC_HOME"/.bashrc "$FC_HOME"/.profile 2>/dev/null || true
# agent-desktop launches apps only when the user's runtime folder exists; without a login nobody makes it
install -d -m 755 /run/user && install -d -m 700 -o "$FC_USER" -g "$FC_USER" "/run/user/$(id -u "$FC_USER")"

# -- secrets
install -d -m 755 "$FC_DATA"
install -d -m 700 "$FC_DATA/vm"
install -d -m 700 -o fcgateway -g fcgateway "$FC_DATA/gateway"
secret() { python3 -c 'import secrets; print(secrets.token_urlsafe(32))'; }
new_secret() { # file, group
  local file="$1" group="$2"
  [ -s "$file" ] || secret > "$file"
  chown "root:$group" "$file"; chmod 640 "$file"
}
if [ -n "${FC_VM_KEY:-}" ]; then printf '%s\n' "$FC_VM_KEY" > "$FC_DATA/vm-key"; fi
fresh_vm=""; [ -s "$FC_DATA/vm-key" ] || fresh_vm=1
new_secret "$FC_DATA/vm-key" fcgateway
new_secret "$FC_DATA/link-token" fcgateway

# -- gateway keys: one for the virtual computer server's browser tools, one admin key for people
gw() { runuser -u fcgateway -- env NOHEAD_DATA="$FC_DATA/gateway" "$NODE" "$NOHEAD" gateway "$@"; }
keys="$(gw keys list)"
key_of() { python3 -c 'import json,sys; print(json.load(sys.stdin)["key"])'; }
if ! printf '%s' "$keys" | grep -q '"name": "computer-vm"' || [ ! -s "$FC_DATA/nohead-key" ]; then
  gw keys revoke computer-vm >/dev/null 2>&1 || true
  gw keys add computer-vm | key_of > "$FC_DATA/nohead-key"
fi
chmod 600 "$FC_DATA/nohead-key"
first_admin=""
if ! printf '%s' "$keys" | grep -q '"admin": true'; then
  first_admin="$(gw keys add admin --admin | key_of)"
  printf '%s\n' "$first_admin" > "$FC_DATA/admin-key"; chmod 600 "$FC_DATA/admin-key"
fi

# -- the NoHeadless extension, packed with this computer's own key (a stable ID across image updates)
install -d -m 755 "$FC_DATA/extension"
packed="$("$NODE" "$FC_LIB/pack-crx.mjs" "$FC_LIB/extension" "$FC_DATA/extension.pem" "$FC_DATA/extension" "http://127.0.0.1:$FC_EXT_PORT")"
chmod 600 "$FC_DATA/extension.pem"
EXT_ID="$(printf '%s' "$packed" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')"
chmod -R a+rX "$FC_DATA/extension"

# -- Chrome: force-install the extension, quiet first-run prompts; register the native messaging host
install -d /etc/opt/chrome/policies/managed /etc/opt/chrome/native-messaging-hosts
cat > /etc/opt/chrome/policies/managed/full-computer.json <<JSON
{
  "ExtensionInstallForcelist": ["$EXT_ID;http://127.0.0.1:$FC_EXT_PORT/updates.xml"],
  "ExtensionInstallSources": ["http://127.0.0.1:$FC_EXT_PORT/*"],
  "DefaultBrowserSettingEnabled": false,
  "MetricsReportingEnabled": false,
  "PromotionalTabsEnabled": false,
  "PrivacySandboxPromptEnabled": false,
  "PrivacySandboxAdTopicsEnabled": false,
  "PrivacySandboxSiteEnabledAdsEnabled": false,
  "PrivacySandboxAdMeasurementEnabled": false,
  "BackgroundModeEnabled": false,
  "AutofillCreditCardEnabled": false,
  "PasswordManagerEnabled": ${FC_CHROME_PASSWORDS:-true}
}
JSON
cat > /etc/opt/chrome/native-messaging-hosts/dev.nohead.host.json <<JSON
{
  "name": "dev.nohead.host",
  "description": "NoHeadless native host",
  "path": "$FC_LIB/nohead-host",
  "type": "stdio",
  "allowed_origins": ["chrome-extension://$EXT_ID/"]
}
JSON

# -- NoHeadless (as the desktop user): link to the gateway, and this computer's policy
runuser -u "$FC_USER" -- env HOME="$FC_HOME" "$NODE" "$NOHEAD" link set "tcp://127.0.0.1:$FC_LINK_PORT" "$(cat "$FC_DATA/link-token")" >/dev/null
runuser -u "$FC_USER" -- env HOME="$FC_HOME" python3 - <<'PY'
import json, os
path = os.path.expanduser("~/.nohead/config.json")
try: config = json.load(open(path))
except Exception: config = {}
# A computer of its own: agents may run page scripts; downloads land in ~/Downloads.
config.setdefault("allowEvaluate", True)
config.setdefault("downloadDir", "~/Downloads")
json.dump(config, open(path, "w"), indent=2)
PY

# -- what to tell the person
cat > "$FC_DATA/README" <<TXT
Full Computer
  NeuralNetUI virtual computer URL : http(s)://<this host>[:$FC_PORT]/vm/mcp
  NeuralNetUI virtual computer key : $FC_DATA/vm-key
  MCP for other clients            : http(s)://<this host>[:$FC_PORT]/mcp  (API key, or OAuth on the public URL)
  Web desktop                      : http(s)://<this host>[:$FC_PORT]/desktop/  (admin key)
  Admin UI                         : http://<this host>:$FC_PORT/admin/   (admin key; not on the public URL)
  Admin key                        : $FC_DATA/admin-key (created once; delete the file after storing it elsewhere)
TXT
echo "Full Computer ready (Chrome extension $EXT_ID)."
echo "  NeuralNetUI: URL http://<host>:$FC_PORT/vm/mcp  key: $([ -n "$fresh_vm" ] && cat "$FC_DATA/vm-key" || echo "in $FC_DATA/vm-key")"
[ -n "$first_admin" ] && echo "  Admin key (shown once; also in $FC_DATA/admin-key): $first_admin"
echo "  Web desktop: http://<host>:$FC_PORT/desktop/   MCP: http://<host>:$FC_PORT/mcp"
