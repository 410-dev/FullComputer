#!/bin/bash
# The NoHeadless gateway: the front door. /mcp offers the browser (Chrome) and the computer's tools together, with API
# keys and OAuth (Claude, ChatGPT); /vm forwards to the virtual computer server (NeuralNetUI); /desktop is noVNC.
. /usr/local/lib/full-computer/common.sh
export NOHEAD_DATA="$FC_DATA/gateway" NOHEAD_PORT="$FC_PORT" NOHEAD_BIND="$FC_BIND" NOHEAD_LINK_PORT="$FC_LINK_PORT" NOHEAD_LINK_BIND=127.0.0.1 \
  NOHEAD_PUBLIC_PORT="$FC_PUBLIC_PORT" NOHEAD_PUBLIC_BIND="$FC_PUBLIC_BIND" NOHEAD_PUBLIC_URLS="${FC_PUBLIC_URLS:-${NOHEAD_PUBLIC_URLS:-}}" \
  NOHEAD_LINK_TOKEN="$(cat "$FC_DATA/link-token")"
export NOHEAD_UPSTREAMS='[{"name":"computer","url":"http://127.0.0.1:'"$FC_VM_PORT"'/mcp","headers":{"Authorization":"Bearer @'"$FC_DATA"'/vm-key","X-NNUI-User":"full-computer"},"instructions":"The same computer also offers its own tools: computer_info, shell_run/shell_start/shell_output/shell_jobs/shell_kill (bash in the shared home folder), and screen_capture, mouse and keyboard for the whole desktop (any app, including Chrome windows and dialogs the browser tools cannot reach). For desktop apps other than web pages prefer the desktop_* tools: desktop_list_windows and desktop_snapshot read an app as elements with refs, desktop_click, desktop_set_value and the others act on a ref without pixels; snapshot again to check the result, and open a menu before clicking its items. Coordinates for mouse are in screen_capture pixels, not in the browser screenshot."}]'
export NOHEAD_PROXIES='[{"prefix":"/vm","target":"http://127.0.0.1:'"$FC_VM_PORT"'","auth":"upstream","public":true},{"prefix":"/desktop","target":"http://127.0.0.1:'"$FC_NOVNC_PORT"'","auth":"admin","public":true,"index":"/vnc.html?autoconnect=1&resize=scale&reconnect=1&path=desktop/websockify"}]'
exec "$NODE" "$NOHEAD" gateway serve
