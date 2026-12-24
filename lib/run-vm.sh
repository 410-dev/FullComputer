#!/bin/bash
# The NeuralNetUI virtual computer server (shell, files, screen, mouse, keyboard, apps by element; browser = Chrome via NoHeadless).
# Listens on 127.0.0.1 only: NeuralNetUI reaches it through the gateway at /vm, other clients through /mcp.
. /usr/local/lib/full-computer/common.sh
export NNUI_VM_KEY="$(cat "$FC_DATA/vm-key")" NNUI_VM_BIND=127.0.0.1 NNUI_VM_PORT="$FC_VM_PORT" NNUI_VM_HOME="$FC_DATA/vm" \
  NNUI_VM_SHARED_USER="$FC_USER" NNUI_VM_BROWSER=noheadless NNUI_VM_NOHEAD_URL="http://127.0.0.1:$FC_PORT" \
  NNUI_VM_NOHEAD_KEY_FILE="$FC_DATA/nohead-key"
# the link to NeuralNetUI (written by --join) and the screen NeuralNetUI's web desktop shows over it
export NNUI_VM_LINK_FILE="$FC_DATA/link.json" NNUI_VM_VNC_PORT="$FC_VNC_PORT"
# desktop_* tools: agent-desktop runs as the desktop user inside the desktop's own session
export XDG_RUNTIME_DIR="$FC_RUNTIME" DBUS_SESSION_BUS_ADDRESS="$FC_BUS" NNUI_VM_AGENT_DESKTOP="$(command -v agent-desktop || true)"
[ -n "${XAUTHORITY:-}" ] || unset XAUTHORITY
exec python3 "$FC_LIB/neuralnetui_vm.py" --config "$FC_DATA/vm/config.json"
