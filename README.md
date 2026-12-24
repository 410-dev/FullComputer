# Full Computer

[English](README.en.md)

AI가 사람처럼 쓰는 **데스크톱 컴퓨터**입니다. 가상 화면 위의 Ubuntu XFCE 데스크톱과 **Google Chrome**을 갖추고, 하나의 주소로 다음을 제공합니다.

- **[NeuralNetUI](https://github.com/410-dev/NeuralNetUI)의 가상 컴퓨터:** 셸, 파일, 화면 캡처, 마우스, 키보드, 그리고 이 컴퓨터의 Chrome을 쓰는 브라우저 도구
- **다른 AI용 MCP:** Claude, ChatGPT, Gemini CLI, Claude Code 등이 같은 컴퓨터에 붙어 브라우저 도구와 컴퓨터 도구를 함께 씁니다.
  - 공개 주소에서는 OAuth로 연결해요.
  - tailnet이나 LAN에서는 API 키로 연결해요.
- **웹 데스크톱(noVNC):** 사람이 브라우저로 화면을 보고, 로그인이나 캡차를 직접 처리합니다.

모든 사용자(NeuralNetUI, Claude, ChatGPT, 사람)는 같은 데스크톱 사용자(`computer`)를 함께 써요. 홈 폴더, 화면, Chrome 프로필(로그인과 쿠키)이 모두 같습니다.

```
                    ┌──────────────────── Full Computer (Docker 컨테이너 또는 LXC) ────────────────────┐
 NeuralNetUI ──/vm──┼─▶ NoHeadless 게이트웨이 :7333 ─/vm──────▶ 가상 컴퓨터 서버 (neuralnetui_vm.py)    │
 Claude/ChatGPT ────┼─▶  (API 키 · OAuth 2.1)    ─/mcp─┬─────▶  셸 · 파일 · 화면 · 마우스 · 키보드      │
   (/mcp, OAuth)    │                                  └─────▶ Chrome ◀─ NoHeadless 확장 ◀─ 네이티브 호스트 │
 사람 ──/desktop────┼─▶  (관리자 키로 로그인)    ─/desktop─▶ noVNC ─▶ Xvnc :1 (XFCE + Chrome)          │
                    │ 공개 리스너 :7335 ◀── Cloudflare Tunnel (컨테이너 안) / Tailscale Funnel              │
                    └──────────────────────────────────────────────────────────────────────────────────┘
```

| 구성 요소 | 역할 |
| --- | --- |
| [NoHeadlessMCP](https://github.com/410-dev/NoHeadlessMCP) (서브모듈) | Chrome 확장과 네이티브 호스트로 실제 Chrome을 제어하고, 게이트웨이가 정문 역할을 합니다. 게이트웨이는 MCP, OAuth, API 키, 관리 UI를 맡고, 컴퓨터 도구를 합쳐 주고, `/vm`과 `/desktop`을 프록시합니다. |
| NeuralNetUI `vm-agent/neuralnetui_vm.py` | 셸, 파일, 화면, 입력, 앱 조작(`desktop_*`) 도구를 제공해요. `NNUI_VM_BROWSER=noheadless`로 브라우저 도구를 이 컴퓨터의 Chrome에 연결하고, `NNUI_VM_SHARED_USER`로 작업 공간 하나를 모두가 함께 씁니다. |
| [agent-desktop](https://github.com/vercel-labs/agent-desktop) | 접근성 트리(AT-SPI)로 데스크톱 앱의 버튼, 메뉴, 입력란을 읽고 조작해요. `install.sh`가 정해진 버전을 SHA-256으로 확인하고 설치합니다. |
| TigerVNC(Xvnc), XFCE, noVNC | 가상 화면, 데스크톱, 웹 데스크톱을 맡아요. |
| Google Chrome | 확장 프로그램은 Chrome 정책으로 강제 설치돼요. 확장 서명 키는 데이터 볼륨에 있어서, 이미지를 업데이트해도 확장 ID가 바뀌지 않습니다. |

amd64와 arm64(Apple Silicon Docker 포함)를 지원합니다.

## NeuralNetUI에서 설치 (가장 쉬움)

NeuralNetUI의 **설정 > 컴퓨터**에서 Full Computer를 고르고 명령어를 복사해 실행하면 설치와 연결이 함께 끝납니다. 컴퓨터가 NeuralNetUI로 먼저 접속하므로 포트, 터널, 주소, 키가 필요 없어요. 웹 데스크톱도 NeuralNetUI 안에서 열립니다.

이미 돌고 있는 Full Computer는 같은 화면의 일회용 코드로 연결합니다(NeuralNetUI 2.0의 가상 컴퓨터 서버 1.4.0 이상).

```bash
docker exec -it -e NNUI_VM_LINK_FILE=/var/lib/full-computer/link.json full-computer \
  python3 /usr/local/lib/full-computer/neuralnetui_vm.py --join https://<NeuralNetUI 주소> --code XXXX-XXXX-XXXX --kind full
```

아래는 직접 설치하고 주소와 키로 쓰는 방법입니다.

## Docker로 실행

```bash
git clone --recursive https://github.com/410-dev/FullComputer && cd FullComputer
cp .env.example .env        # 포트, 화면 크기, 공개 주소, Cloudflare 토큰 등
docker compose up -d --build
docker compose logs computer   # 처음 시작할 때 NeuralNetUI 키와 관리자 키가 출력됩니다
```

| 주소 (기본 `http://127.0.0.1:7333`) | 용도 | 인증 |
| --- | --- | --- |
| `/vm/mcp` | NeuralNetUI의 **설정 > MCP·가상 컴퓨터**에 등록할 주소 | 가상 컴퓨터 키 (`/var/lib/full-computer/vm-key`) |
| `/mcp` | 다른 AI용 MCP (브라우저 도구와 컴퓨터 도구) | API 키 `nhk_…` 또는 OAuth |
| `/desktop/` | 웹 데스크톱 | 관리자 키 (TOTP를 설정했다면 코드도 필요) |
| `/admin/` | 게이트웨이 관리 UI (API 키, OAuth 승인, 탭) | 관리자 키. 공개 주소에서는 열리지 않아요. |

키와 설정은 `data` 볼륨(`/var/lib/full-computer`)에, 데스크톱 사용자의 파일과 Chrome 프로필은 `home` 볼륨(`/home/computer`)에 남아요.

```bash
docker exec full-computer cat /var/lib/full-computer/vm-key       # NeuralNetUI 키
docker exec full-computer cat /var/lib/full-computer/admin-key    # 처음 만든 관리자 키 (보관한 뒤 지워도 됩니다)
# 다른 AI용 API 키 만들기
docker exec full-computer runuser -u fcgateway -- env NOHEAD_DATA=/var/lib/full-computer/gateway \
  node /usr/local/lib/full-computer/nohead/nohead.mjs gateway keys add claude-code
```

## LXC나 VM에 바로 설치 (Docker 없이)

Ubuntu(26.04에서 테스트)나 Debian 계열에서 실행합니다. 서비스는 systemd(`full-computer.target`)로 돌아요.

```bash
git clone --recursive https://github.com/410-dev/FullComputer && cd FullComputer
sudo ./install.sh --public-url https://computer.example.com --tunnel-token '<Cloudflare 터널 토큰>'
```

- **설정:** `/etc/full-computer/env`를 고치고 `systemctl restart full-computer.target`으로 반영합니다.
- **로그:** `/var/log/full-computer/*.log`에 있어요.
- **키:** 처음 만든 키는 `journalctl -u fc-init`과 `/var/lib/full-computer/`에서 볼 수 있어요.
- **LXC 컨테이너:** 이 LXC 안에서 다시 Docker로 테스트하려면 LXC에 `nesting=1`이 필요합니다. Chrome 샌드박스는 사용자 네임스페이스를 쓸 수 있으면 켜지고, 아니면 자동으로 꺼져요(`FC_CHROME_SANDBOX`).

## 공개 주소 (Claude, ChatGPT)

Claude나 ChatGPT 같은 호스팅 클라이언트는 **공개 HTTPS 주소와 OAuth**가 필요합니다. 공개 리스너(7335)는 MCP, OAuth, `/vm`, `/desktop`만 열고, 관리 UI는 열지 않아요.

- **Cloudflare Tunnel:** `.env`(또는 `/etc/full-computer/env`)에 `CLOUDFLARE_TUNNEL_TOKEN`과 `FC_PUBLIC_URLS=https://<호스트>`를 넣습니다. 그다음 Cloudflare 대시보드에서 터널의 공개 호스트명을 `http://localhost:7335`로 연결해요.
- **Tailscale Funnel:** 호스트에서 `tailscale funnel --bg 7335`를 실행하고, `FC_PUBLIC_URLS`에 Funnel 주소를 넣습니다.

OAuth 승인 화면은 관리자 키와 TOTP 코드를 요구해요. TOTP는 한 번만 설정하면 됩니다.

```bash
docker exec -it full-computer runuser -u fcgateway -- env NOHEAD_DATA=/var/lib/full-computer/gateway \
  node /usr/local/lib/full-computer/nohead/nohead.mjs gateway totp setup --qr
# 인증 앱에 추가한 뒤: ... gateway totp activate <6자리 코드>
```

| 클라이언트 | 연결 |
| --- | --- |
| Claude (claude.ai, 데스크톱, 모바일) | 설정 → 커넥터 → 사용자 지정 커넥터 추가 → `https://<공개 주소>/mcp` |
| ChatGPT | 설정 → 앱 및 커넥터 → 고급 → 개발자 모드 → 커넥터 만들기 → `https://<공개 주소>/mcp`, OAuth |
| Claude Code | `claude mcp add --transport http computer http://<호스트>:7333/mcp --header "Authorization: Bearer nhk_…"` |
| NeuralNetUI | 가상 컴퓨터 주소 `https://<공개 주소>/vm/mcp`와 가상 컴퓨터 키 |

## 도구

**브라우저(Chrome):**
- 탭: `tab_open`, `navigate`, `back`, `forward`, `reload`, `wait_for`
- 페이지 읽기: `snapshot`, `get_content`, `get_html`, `screenshot`
- 입력: `click`, `type`, `fill_form`, `press_key`, `select_option`, `hover`, `drag`, `scroll`
- 개발자 도구: `evaluate`, `console_logs`, `network_log`, `network_capture`, `network_body`
- 미디어: `list_media`, `download_media`

에이전트마다 자기 창과 탭에서 일해요. NeuralNetUI에서는 같은 도구에 `browser_` 접두어가 붙고, 채팅마다 자기 탭을 씁니다.

**컴퓨터:**
- `computer_info`
- 셸: `shell_run`, `shell_start`, `shell_output`, `shell_jobs`, `shell_kill`
- 화면과 입력: `screen_capture`, `mouse`, `keyboard`

화면과 입력 도구는 Chrome 창 밖의 앱과 대화상자까지 다룹니다.

**데스크톱 앱(agent-desktop):**
- 읽기: `desktop_list_apps`, `desktop_list_windows`, `desktop_list_surfaces`, `desktop_snapshot`, `desktop_find`, `desktop_get`, `desktop_wait`
- 앱과 창: `desktop_launch`, `desktop_close_app`, `desktop_focus_window`
- 조작: `desktop_click`, `desktop_right_click`, `desktop_set_value`, `desktop_type`, `desktop_select`, `desktop_check`, `desktop_uncheck`, `desktop_expand`, `desktop_collapse`, `desktop_scroll_to`

`desktop_snapshot`이 창의 요소마다 `@s…:e5` 같은 번호를 붙이고, 나머지 도구는 그 번호로 조작합니다. 좌표가 필요 없고 마우스도 움직이지 않아요. Chrome 창은 이 목록에 나오지 않으니 브라우저 도구를 쓰고, 드래그나 단축키, 접근성을 지원하지 않는 앱은 화면과 입력 도구를 씁니다. 셸에서 `agent-desktop`을 직접 불러도 됩니다.

## 개발

```bash
scripts/build-local.sh            # 이 저장소가 NeuralNetUI의 vm-agent/full-computer에 있을 때, ../neuralnetui_vm.py로 빌드
docker compose up -d && docker compose logs -f computer
docker exec full-computer supervisorctl -c /etc/supervisor/full-computer.conf status
```

| 파일 | 내용 |
| --- | --- |
| `install.sh` | 설치 스크립트 하나로 Docker 이미지(`--container`)와 LXC 설치를 모두 처리해요. |
| `lib/init.sh` | 시작할 때마다 실행돼요. 키, 확장 패키징, Chrome 정책, 네이티브 호스트, 게이트웨이 연결을 준비합니다. |
| `lib/run-*.sh` | 서비스별 실행 스크립트예요. supervisord(`services/supervisord.conf`)와 systemd(`services/systemd/`)가 함께 써요. |
| `lib/pack-crx.mjs` | 의존성 없는 CRX3 패키저와 업데이트 매니페스트 생성기예요. |
