#!/usr/bin/env bash
# install.sh — 시스템 도구 설치 스크립트
# Claude Code 멀티에이전트 하네스에 필요한 시스템 도구를 설치합니다.
# Ubuntu/Debian 및 macOS(Homebrew) 기준.

set -euo pipefail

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

# ── OS 감지 ───────────────────────────────────────────────────────────────
detect_os() {
    if [[ "$OSTYPE" == "darwin"* ]]; then
        echo "macos"
    elif [[ -f /etc/debian_version ]]; then
        echo "debian"
    else
        echo "unknown"
    fi
}

OS=$(detect_os)
info "감지된 OS: $OS"

if [[ "$OS" == "unknown" ]]; then
    warn "지원되지 않는 OS입니다. Ubuntu/Debian 또는 macOS만 지원합니다."
    warn "수동 설치가 필요할 수 있습니다."
fi

# ── 버전 비교 헬퍼 ────────────────────────────────────────────────────────
version_ge() {
    # $1 >= $2 이면 0(true) 반환
    printf '%s\n%s\n' "$2" "$1" | sort -V -C
}

# ── tmux 설치 (3.5a 이상 권장) ────────────────────────────────────────────
install_tmux() {
    info "tmux 확인 중..."
    if command -v tmux &>/dev/null; then
        TMUX_VER=$(tmux -V | grep -oP '[\d.]+[a-z]?' | head -1)
        success "tmux 이미 설치됨: $TMUX_VER"
        return
    fi

    info "tmux 설치 중..."
    if [[ "$OS" == "debian" ]]; then
        sudo apt-get update -qq
        sudo apt-get install -y tmux
    elif [[ "$OS" == "macos" ]]; then
        brew install tmux
    fi
    success "tmux 설치 완료: $(tmux -V)"
}

# ── rclone 설치 ───────────────────────────────────────────────────────────
install_rclone() {
    info "rclone 확인 중..."
    if command -v rclone &>/dev/null; then
        success "rclone 이미 설치됨: $(rclone --version 2>&1 | head -1)"
        return
    fi

    info "rclone 설치 중..."
    if [[ "$OS" == "debian" ]]; then
        curl -fsSL https://rclone.org/install.sh | sudo bash
    elif [[ "$OS" == "macos" ]]; then
        brew install rclone
    fi
    success "rclone 설치 완료: $(rclone --version 2>&1 | head -1)"
}

# ── Node.js 22 이상 설치 ─────────────────────────────────────────────────
install_nodejs() {
    info "Node.js 확인 중..."
    if command -v node &>/dev/null; then
        NODE_VER=$(node --version | grep -oP '\d+' | head -1)
        if [[ "$NODE_VER" -ge 22 ]]; then
            success "Node.js 이미 설치됨 (v${NODE_VER}, v22+ 요구사항 충족)"
            return
        else
            warn "Node.js v${NODE_VER}가 설치되어 있으나 v22 이상이 필요합니다. 업그레이드를 진행합니다."
        fi
    fi

    info "Node.js 22 설치 중..."
    if [[ "$OS" == "debian" ]]; then
        # NodeSource 공식 저장소 사용
        curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
        sudo apt-get install -y nodejs
    elif [[ "$OS" == "macos" ]]; then
        brew install node@22
        brew link --overwrite node@22
    fi
    success "Node.js 설치 완료: $(node --version)"
}

# ── Google Chrome 설치 ───────────────────────────────────────────────────
# (NotebookLM CLI의 headless 인증에 사용)
install_chrome() {
    info "Google Chrome 확인 중..."
    if command -v google-chrome &>/dev/null || command -v google-chrome-stable &>/dev/null; then
        CHROME_VER=$(google-chrome --version 2>/dev/null || google-chrome-stable --version 2>/dev/null || echo "unknown")
        success "Google Chrome 이미 설치됨: $CHROME_VER"
        return
    fi

    info "Google Chrome 설치 중..."
    if [[ "$OS" == "debian" ]]; then
        wget -q -O /tmp/google-chrome.deb \
            https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
        sudo apt-get install -y /tmp/google-chrome.deb || \
            sudo dpkg --configure -a && sudo apt-get install -f -y
        rm -f /tmp/google-chrome.deb
    elif [[ "$OS" == "macos" ]]; then
        brew install --cask google-chrome
    fi

    if command -v google-chrome &>/dev/null; then
        success "Google Chrome 설치 완료: $(google-chrome --version)"
    else
        warn "Google Chrome 설치에 문제가 있을 수 있습니다. 수동 확인 권장."
    fi
}

# ── (선택) rtk — Rust Token Killer ────────────────────────────────────────
# rtk는 Claude Code의 토큰 사용량을 최적화하는 개인 도구입니다.
# 설치가 필요한 경우 별도 가이드를 참조하거나 개발자에게 문의하세요.
# 이 스크립트에서는 자동 설치를 제공하지 않습니다.
check_rtk_optional() {
    info "rtk(선택적 도구) 확인 중..."
    if command -v rtk &>/dev/null; then
        success "rtk 이미 설치됨: $(rtk --version 2>/dev/null | head -1 || echo 'unknown')"
        info "  rtk는 Claude Code와 함께 사용 시 Bash 출력을 압축하여 토큰 효율을 높입니다."
    else
        warn "rtk가 설치되어 있지 않습니다."
        warn "  rtk는 선택적 도구입니다. 없어도 하네스 동작에 문제 없습니다."
        warn "  설치 방법: https://github.com/revfactory/rtk (또는 개발자에게 문의)"
    fi
}

# ── 실행 ─────────────────────────────────────────────────────────────────
echo ""
echo "=================================================="
echo "  Claude Code 멀티에이전트 하네스 — 시스템 설치"
echo "=================================================="
echo ""

install_tmux
install_rclone
install_nodejs
install_chrome
check_rtk_optional

echo ""
echo "=================================================="
success "시스템 도구 설치 완료"
echo "=================================================="
echo ""
info "다음 단계: bash setup-claude.sh"
echo ""
