#!/usr/bin/env bash
# setup-claude.sh — Claude Code CLI 및 관련 도구 설치
# npm global prefix 설정, Claude Code, claude-recap, notebooklm-mcp-cli 설치.
# ntfy 채널 생성 및 ~/.claude/settings.json 초기화를 수행합니다.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── 색상 출력 ─────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info()    { echo -e "${BLUE}[INFO]${NC} $*"; }
success() { echo -e "${GREEN}[OK]${NC} $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC} $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*" >&2; }

echo ""
echo "=================================================="
echo "  Claude Code 설치 및 환경 설정"
echo "=================================================="
echo ""

# ── Step 1: npm global prefix 설정 ───────────────────────────────────────
info "npm global prefix 설정 중..."
NPM_GLOBAL="$HOME/.npm-global"
mkdir -p "$NPM_GLOBAL"
npm config set prefix "$NPM_GLOBAL"

# PATH 설정 (bashrc / zshrc)
NPM_PATH_LINE='export PATH="$HOME/.npm-global/bin:$PATH"'

for RC_FILE in "$HOME/.bashrc" "$HOME/.zshrc"; do
    if [[ -f "$RC_FILE" ]]; then
        if ! grep -qF '.npm-global/bin' "$RC_FILE" 2>/dev/null; then
            echo "$NPM_PATH_LINE" >> "$RC_FILE"
            info "  $RC_FILE 에 PATH 추가됨"
        fi
    fi
done

export PATH="$NPM_GLOBAL/bin:$PATH"
success "npm global prefix: $NPM_GLOBAL"

# ── Step 2: Claude Code CLI 설치 ─────────────────────────────────────────
info "Claude Code CLI 확인 중..."
if command -v claude &>/dev/null; then
    CLAUDE_VER=$(claude --version 2>/dev/null | head -1 || echo "unknown")
    success "Claude Code 이미 설치됨: $CLAUDE_VER"
else
    info "Claude Code CLI 설치 중..."
    npm install -g @anthropic-ai/claude-code
    success "Claude Code 설치 완료: $(claude --version 2>/dev/null | head -1)"
fi

# claude-dangerous alias 설정
ALIAS_LINE='alias claude-dangerous="claude --dangerously-skip-permissions"'
for RC_FILE in "$HOME/.bashrc" "$HOME/.zshrc"; do
    if [[ -f "$RC_FILE" ]]; then
        if ! grep -qF 'dangerously-skip-permissions' "$RC_FILE" 2>/dev/null; then
            echo "$ALIAS_LINE" >> "$RC_FILE"
            info "  claude-dangerous alias 추가됨 → $RC_FILE"
        fi
    fi
done

# ── Step 3: claude-recap 설치 ────────────────────────────────────────────
info "claude-recap 확인 중..."
if npm list -g claude-recap &>/dev/null 2>&1 || command -v claude-recap &>/dev/null; then
    success "claude-recap 이미 설치됨"
else
    info "claude-recap 설치 중..."
    npm install -g claude-recap 2>/dev/null || warn "claude-recap 설치 실패 (선택적 도구, 계속 진행)"
fi

# ── Step 4: notebooklm-mcp-cli 설치 ─────────────────────────────────────
info "notebooklm-mcp-cli 확인 중..."
if command -v nlm &>/dev/null; then
    success "nlm 이미 설치됨: $(nlm --version 2>/dev/null || echo 'unknown')"
else
    info "notebooklm-mcp-cli 설치 중 (pip)..."
    if command -v pip3 &>/dev/null; then
        pip3 install notebooklm-mcp-cli --user
    elif command -v pip &>/dev/null; then
        pip install notebooklm-mcp-cli --user
    else
        error "pip/pip3가 없습니다. Python 및 pip를 먼저 설치하세요."
        exit 1
    fi

    # PATH에 .local/bin 추가
    LOCAL_BIN_LINE='export PATH="$HOME/.local/bin:$PATH"'
    for RC_FILE in "$HOME/.bashrc" "$HOME/.zshrc"; do
        if [[ -f "$RC_FILE" ]]; then
            if ! grep -qF '.local/bin' "$RC_FILE" 2>/dev/null; then
                echo "$LOCAL_BIN_LINE" >> "$RC_FILE"
                info "  $RC_FILE 에 .local/bin PATH 추가됨"
            fi
        fi
    done
    export PATH="$HOME/.local/bin:$PATH"
    success "notebooklm-mcp-cli 설치 완료"
fi

# ── Step 5: nlm login ────────────────────────────────────────────────────
info "NotebookLM 인증 진행..."
if command -v nlm &>/dev/null; then
    echo ""
    warn "브라우저가 열리면 Google 계정으로 로그인하세요."
    warn "headless 환경에서는 nlm-reauth 스킬을 참조하세요."
    echo ""
    nlm login || warn "nlm login 실패. 나중에 수동으로 'nlm login' 실행 필요."
else
    warn "nlm 명령을 찾을 수 없습니다. 셸 재시작 후 'nlm login' 수동 실행 필요."
fi

# ── Step 6: ntfy 채널 생성 ───────────────────────────────────────────────
info "ntfy 알림 채널 생성 중..."
PROJECT_SLUG_HINT="${1:-myproject}"
RANDOM_HEX=$(openssl rand -hex 4)
NTFY_CHANNEL="${PROJECT_SLUG_HINT}-${RANDOM_HEX}"

echo ""
info "생성된 ntfy 채널: ${NTFY_CHANNEL}"
info "구독 URL: https://ntfy.sh/${NTFY_CHANNEL}"
info "모바일 앱에서 이 채널을 구독하면 Claude 완료 알림을 받을 수 있습니다."
echo ""

# 채널명 저장 (init-project.sh에서 참조)
echo "NTFY_CHANNEL=${NTFY_CHANNEL}" > "$SCRIPT_DIR/.ntfy_channel"
success "ntfy 채널 저장됨: .ntfy_channel"

# ── Step 7: ~/.claude/settings.json 생성 ─────────────────────────────────
info "~/.claude/settings.json 생성 중..."
mkdir -p "$HOME/.claude"

SETTINGS_TEMPLATE="$SCRIPT_DIR/templates/settings/settings.json.template"
if [[ -f "$SETTINGS_TEMPLATE" ]]; then
    sed "s/{{NTFY_CHANNEL}}/${NTFY_CHANNEL}/g" "$SETTINGS_TEMPLATE" \
        > "$HOME/.claude/settings.json"
    success "~/.claude/settings.json 생성 완료"
else
    warn "settings.json.template를 찾을 수 없습니다. 수동 설정이 필요합니다."
fi

# ── Step 8: 하네스 마켓플레이스 등록 안내 ────────────────────────────────
echo ""
echo "=================================================="
warn "[수동 작업 필요] 하네스 플러그인 설치"
echo "=================================================="
echo ""
info "Claude Code 실행 후 아래 명령을 실행하세요:"
echo ""
echo "  /install harness"
echo ""
info "이 명령은 Claude Code 내부에서만 실행 가능합니다."
info "harness-marketplace의 스킬들이 ~/.claude/skills/ 에 설치됩니다."
echo ""

# ── 완료 ─────────────────────────────────────────────────────────────────
echo "=================================================="
success "Claude Code 설치 및 설정 완료"
echo "=================================================="
echo ""
info "셸을 재시작하거나 다음을 실행하세요:"
echo "  source ~/.bashrc  # 또는 source ~/.zshrc"
echo ""
info "다음 단계: bash init-project.sh"
echo ""
