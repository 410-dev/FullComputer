#!/bin/sh
# Builds the image with the neuralnetui_vm.py next to this repository (when it sits in NeuralNetUI's vm-agent/),
# so changes to the virtual computer server are tested before they are pushed.
set -e
cd "$(dirname "$0")/.."
if [ -f ../neuralnetui_vm.py ]; then cp ../neuralnetui_vm.py vm-source/neuralnetui_vm.py; echo "using ../neuralnetui_vm.py"; fi
docker compose build "$@"
