# syntax=docker/dockerfile:1
# Full Computer: Ubuntu desktop (XFCE) + Google Chrome + NoHeadless + the NeuralNetUI virtual computer server.
#   git clone --recursive https://github.com/410-dev/FullComputer && cd FullComputer && docker compose up -d --build
# Multi-arch: linux/amd64 and linux/arm64 (Google Chrome ships both).

FROM node:24-bookworm-slim AS nohead
RUN npm i -g pnpm@12 >/dev/null 2>&1
WORKDIR /src
COPY NoHeadlessMCP/package.json NoHeadlessMCP/pnpm-workspace.yaml NoHeadlessMCP/pnpm-lock.yaml NoHeadlessMCP/tsconfig.json ./
COPY NoHeadlessMCP/packages packages
RUN pnpm install --frozen-lockfile --filter @nohead/host... --filter @nohead/extension... \
 && pnpm --filter @nohead/host --filter @nohead/extension run build \
 && mkdir /out && cp packages/host/dist/nohead.mjs /out/ && cp -r packages/extension/dist/chrome /out/extension

FROM ubuntu:26.04
# Where the virtual computer server comes from (NeuralNetUI's vm-agent/neuralnetui_vm.py, 1.2.0 or newer).
ARG NNUI_VM_URL=https://raw.githubusercontent.com/410-dev/NeuralNetUI/2.0-devel/vm-agent/neuralnetui_vm.py
ENV LANG=C.UTF-8 TZ=UTC
COPY --from=node:24-bookworm-slim /usr/local/bin/node /usr/local/bin/node
# system packages, Chrome and cloudflared: their own layer, rebuilt only when install.sh changes
COPY install.sh /tmp/fc/install.sh
RUN bash /tmp/fc/install.sh --container --deps-only
COPY --from=nohead /out /tmp/nohead
COPY lib /tmp/fc/lib
COPY services /tmp/fc/services
COPY vm-source /tmp/fc/vm-source
RUN src=/tmp/fc/vm-source/neuralnetui_vm.py; [ -s "$src" ] || src="$NNUI_VM_URL"; \
    bash /tmp/fc/install.sh --container --skip-deps --prebuilt /tmp/nohead --vm-source "$src" && rm -rf /tmp/fc /tmp/nohead
VOLUME ["/home/computer", "/var/lib/full-computer"]
EXPOSE 7333 7335
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s CMD curl -fsS http://127.0.0.1:7333/health >/dev/null || exit 1
ENTRYPOINT ["/usr/local/lib/full-computer/entrypoint.sh"]
