# NLM 재인증

nlm(notebooklm-mcp-cli) 인증이 만료됐을 때 복구하는 절차.

## 인증 구조 요약

| 계층 | 동작 | 파일 |
|------|------|------|
| 1. CSRF/Session Refresh | 401 오류 시 자동 토큰 갱신 | `~/.notebooklm-mcp-cli/auth.json` |
| 2. Token Reload | 디스크에서 갱신된 토큰 재로드 | 동일 |
| 3. Headless Auth | 저장된 Chrome 프로필로 무인 재인증 | `~/.notebooklm-mcp-cli/chrome-profiles/default/Default/Cookies` |

세션 유효 시간: **약 20분**. 만료 시 1→2→3 순으로 자동 복구. 3단계까지 실패하면 수동 개입 필요.

## 현재 서버 환경

- 서버: `172.16.162.82` (A5000, Ubuntu 20.04, headless)
- nlm 버전: 0.5.26 (Python 3.12 환경)
- Google Chrome: `/usr/bin/google-chrome` (공식 deb 패키지, v147)
- Chrome 프로필: `~/.notebooklm-mcp-cli/chrome-profiles/default/`

## Step 1: 인증 상태 확인

```bash
nlm notebook list 2>&1 | head -3
```

- 노트북 목록 출력 → 정상
- `Authentication expired` → 수동 재인증 필요

## Step 2: 자동 복구 시도

```bash
nlm login
```

저장된 Chrome 프로필이 있으면 headless로 자동 완료됨. 성공 시 종료.

## Step 3: 수동 재인증 (headless 실패 시)

Xvfb + noVNC로 가상 디스플레이를 띄우고 브라우저에서 직접 로그인.

```bash
# 1. 가상 디스플레이 시작
Xvfb :1 -screen 0 1280x800x24 &

# 2. VNC 서버 시작
x11vnc -display :1 -nopw -rfbport 5900 -forever -shared -o /tmp/x11vnc.log &

# 3. noVNC 웹 프록시 시작
websockify --web /usr/share/novnc --heartbeat=30 6081 localhost:5900 &

# 4. nlm login 실행 (Chrome이 :1 디스플레이에 열림)
DISPLAY=:1 nlm login &
```

**브라우저에서 접속:**
- VSCode PORTS 탭 → `6081` 포워딩 추가 → 지구본 아이콘 클릭
- 또는 `http://172.16.162.82:6081/vnc.html`

noVNC Connect 버튼 → Chrome 창에서 Google 로그인 완료.

## Step 4: 완료 후 정리

```bash
pkill -9 x11vnc; pkill -9 websockify; pkill -9 Xvfb; pkill -9 google-chrome
```

## 트러블슈팅

| 증상 | 원인 | 해결 |
|------|------|------|
| noVNC 검은 화면 | Chrome 미실행 | `DISPLAY=:1 nlm login &` 실행 후 새로고침 |
| websockify 다중 프로세스 | 비정상 종료 후 좀비 | `pkill -9 websockify` 후 재시작 |
| `nlm login` headless 타임아웃 | Chrome 프로필 없음 | Step 3 수동 재인증 필요 |
| snap chromium 검은 화면 | snap이 DISPLAY 격리 | `/usr/bin/google-chrome` (deb 설치본) 사용 확인 |
| `notebooklm-mcp` MCP 연결 실패 | Python 버전 충돌 | `uv tool install notebooklm-mcp-cli --python 3.12 --force` |
