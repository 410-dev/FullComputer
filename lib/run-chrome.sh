#!/bin/bash
# Google Chrome on the desktop, with the NoHeadless extension (force-installed by policy). Restarted when closed.
. /usr/local/lib/full-computer/common.sh
wait_display || exit 1
export HOME="$FC_HOME" USER="$FC_USER" XDG_RUNTIME_DIR="/tmp/runtime-$FC_USER"
mkdir -p "$XDG_RUNTIME_DIR" && chmod 700 "$XDG_RUNTIME_DIR"
profile="$FC_HOME/.config/google-chrome"
mkdir -p "$profile"
# A container restart leaves Chrome's single-instance lock behind, which would stop it from starting.
rm -f "$profile"/Singleton{Lock,Socket,Cookie} 2>/dev/null || true
# Chrome's sandbox needs user namespaces; Docker's default profile usually has none (FC_CHROME_SANDBOX=auto tests it).
flags=()
case "${FC_CHROME_SANDBOX:-auto}" in
  0|off|false) flags+=(--no-sandbox) ;;
  auto) unshare --user --map-root-user true 2>/dev/null || flags+=(--no-sandbox) ;;
esac
# its own session bus (notifications, portals) keeps Chrome from logging D-Bus errors
bus=(); command -v dbus-run-session >/dev/null && bus=(dbus-run-session --)
exec "${bus[@]}" google-chrome --user-data-dir="$profile" --no-first-run --no-default-browser-check --password-store=basic \
  --disable-dev-shm-usage --start-maximized --test-type "${flags[@]}" ${FC_CHROME_FLAGS:-} about:blank
