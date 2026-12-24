# Full Computer

[한국어](README.md)

A **desktop computer for AI**: Ubuntu with an XFCE desktop on a virtual screen and **Google Chrome**, offering from one address:

- **A [NeuralNetUI](https://github.com/410-dev/NeuralNetUI) virtual computer**: shell, files, screenshots, mouse and keyboard, plus browser tools that drive this computer's Chrome.
- **MCP for other AIs**: Claude, ChatGPT, Gemini CLI, Claude Code and others use the same computer, with browser and computer tools together. They connect with OAuth on a public URL, or with API keys on a tailnet or LAN.
- **A web desktop (noVNC)** for people: watch the screen, or handle sign-ins and captchas by hand.

Everyone (NeuralNetUI, Claude, ChatGPT, people) shares one desktop user, `computer`: the same home folder, screen and Chrome profile (logins, cookies).

| Part | Role |
| --- | --- |
| [NoHeadlessMCP](https://github.com/410-dev/NoHeadlessMCP) (submodule) | Controls the real Chrome through its extension and native host. Its gateway is the front door: MCP, OAuth, API keys and an admin UI, with the computer's tools merged in and `/vm` and `/desktop` proxied. |
| NeuralNetUI `vm-agent/neuralnetui_vm.py` | Shell, files, screen and input tools. `NNUI_VM_BROWSER=noheadless` puts its browser tools on this Chrome, and `NNUI_VM_SHARED_USER` makes one shared workspace. |
| [agent-desktop](https://github.com/vercel-labs/agent-desktop) | Reads and operates desktop apps by element (buttons, menus, fields) through the accessibility tree: the `desktop_*` tools. Chrome is not covered; use the browser tools. |
| TigerVNC (Xvnc), XFCE, noVNC | Virtual screen, desktop and web desktop. |
| Google Chrome | The extension is force-installed by Chrome policy. Its signing key lives on the data volume, so the extension ID survives image updates. |

Runs on amd64 and arm64, including Docker on Apple Silicon.

## From NeuralNetUI (easiest)

In NeuralNetUI, open **Settings > Computer**, choose Full Computer and run the command it shows. That installs and connects it: the computer calls NeuralNetUI, so no port, tunnel, address or key is needed, and its desktop opens inside NeuralNetUI. The sections below are for installing by hand.

## Docker

```bash
git clone --recursive https://github.com/410-dev/FullComputer && cd FullComputer
cp .env.example .env && docker compose up -d --build
docker compose logs computer      # the first start prints the NeuralNetUI key and an admin key
```

| Path (default `http://127.0.0.1:7333`) | Use | Auth |
| --- | --- | --- |
| `/vm/mcp` | Register in NeuralNetUI under **Settings > MCP · Virtual computer** | virtual computer key (`/var/lib/full-computer/vm-key`) |
| `/mcp` | MCP for other AIs (browser and computer tools) | API key `nhk_…` or OAuth |
| `/desktop/` | Web desktop | admin key (plus a TOTP code once TOTP is set up) |
| `/admin/` | Gateway admin UI (API keys, OAuth approvals, tabs) | admin key; not served on the public URL |

## LXC or VM (no Docker)

```bash
git clone --recursive https://github.com/410-dev/FullComputer && cd FullComputer
sudo ./install.sh --public-url https://computer.example.com --tunnel-token '<Cloudflare tunnel token>'
```

- **Services:** systemd, under `full-computer.target`.
- **Settings:** edit `/etc/full-computer/env`.
- **Logs:** `/var/log/full-computer/`.
- **Docker inside the LXC:** needs `nesting=1`.

## Public URL (Claude, ChatGPT)

Hosted clients need a public HTTPS URL and OAuth. The public listener (port 7335) serves only MCP, OAuth, `/vm` and `/desktop`.

- **Cloudflare Tunnel:** set `CLOUDFLARE_TUNNEL_TOKEN` and `FC_PUBLIC_URLS`, then point the tunnel's hostname at `http://localhost:7335`.
- **Tailscale Funnel:** run `tailscale funnel --bg 7335` on the host.

OAuth approval asks for the admin key and a TOTP code. Set TOTP up once with `nohead gateway totp setup --qr` (see README.md for the full command).
