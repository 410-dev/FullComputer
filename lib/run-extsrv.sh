#!/bin/bash
# Serves the packed NoHeadless extension and its update manifest to Chrome (ExtensionInstallForcelist).
. /usr/local/lib/full-computer/common.sh
exec python3 -m http.server --bind 127.0.0.1 --directory "$FC_DATA/extension" "$FC_EXT_PORT"
