#!/usr/bin/env bash
# init-project.sh — 프로젝트별 하네스 초기화 위저드
# 대화형으로 정보를 수집하고, .harness.conf에 저장한 뒤
# templates/ 파일들을 .claude/ 에 배포합니다.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATES_DIR="$SCRIPT_DIR/templates"

# ── 색상 출력 ─────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

info()    { echo -e "${BLUE}[INFO]${NC} $*"; }
success() { echo -e "${GREEN}[OK]${NC} $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC} $*"; }
prompt()  { echo -e "${CYAN}${BOLD}[?]${NC} $*"; }
header()  { echo -e "\n${BOLD}$*${NC}"; }

# ── 입력 헬퍼 ────────────────────────────────────────────────────────────
ask() {
    local var_name="$1"
    local question="$2"
    local default="${3:-}"
    local value

    if [[ -n "$default" ]]; then
        prompt "$question [기본값: $default]: "
    else
        prompt "$question: "
    fi
    read -r value
    value="${value:-$default}"
    eval "$var_name='$value'"
}

ask_yn() {
    local var_name="$1"
    local question="$2"
    local default="${3:-n}"
    local value

    prompt "$question [y/n, 기본값: $default]: "
    read -r value
    value="${value:-$default}"
    value=$(echo "$value" | tr '[:upper:]' '[:lower:]')
    eval "$var_name='$value'"
}

echo ""
echo "=================================================="
echo "  Claude Code 멀티에이전트 하네스 — 프로젝트 초기화"
echo "=================================================="
echo ""
info "이 위저드는 하네스 설정 파일을 대화형으로 생성합니다."
info "엔터를 누르면 기본값이 사용됩니다."
echo ""

# ── 기존 .harness.conf 로드 ───────────────────────────────────────────────
CONF_FILE="$SCRIPT_DIR/.harness.conf"
if [[ -f "$CONF_FILE" ]]; then
    warn "기존 .harness.conf 파일이 존재합니다."
    ask_yn OVERWRITE "덮어쓰시겠습니까?" "n"
    if [[ "$OVERWRITE" != "y" ]]; then
        info "기존 설정을 로드합니다..."
        source "$CONF_FILE"
        info "로드 완료. 재사용하려면 엔터를 누르세요."
        echo ""
    fi
fi

# ── 섹션 1: 기본 정보 ────────────────────────────────────────────────────
header "=== 1. 기본 프로젝트 정보 ==="

ask DOMAIN "연구/개발 도메인" "${DOMAIN:-음성 딥페이크 탐지}"
ask PROJECT_SLUG "프로젝트 슬러그 (영문 소문자+언더스코어)" "${PROJECT_SLUG:-my_project}"
ask PROJECT_DIR "프로젝트 절대 경로" "${PROJECT_DIR:-$(pwd)}"

# DOMAIN_KEYWORDS: chief-orchestrator 트리거용 키워드
info "도메인 키워드는 chief-orchestrator 스킬의 트리거로 사용됩니다."
info "예시: '음성/오디오/딥페이크/spoofing/TTS/wav'"
ask DOMAIN_KEYWORDS "도메인 키워드 (슬래시로 구분)" "${DOMAIN_KEYWORDS:-관련키워드1/관련키워드2/관련키워드3}"

# ── 섹션 2: Experiment Runner ─────────────────────────────────────────────
header "=== 2. Experiment Runner 설정 (Docker 기반 실험 큐) ==="
ask_yn USE_EXPERIMENT_RUNNER "Docker 기반 Experiment Runner를 사용하시겠습니까?" "${USE_EXPERIMENT_RUNNER:-n}"

if [[ "$USE_EXPERIMENT_RUNNER" == "y" ]]; then
    ask DOCKER_IMAGE "Docker 이미지명" "${DOCKER_IMAGE:-myproject_env:latest}"
    ask GPU_COUNT "GPU 수" "${GPU_COUNT:-1}"
    ask DATASET_PATH "호스트 데이터셋 경로" "${DATASET_PATH:-/data/datasets}"
    ask MOUNT_PATH "컨테이너 내 마운트 경로" "${MOUNT_PATH:-/data}"
    ask RESULTS_PATH "실험 결과 저장 경로" "${RESULTS_PATH:-${PROJECT_DIR}/results}"
    ask EXPERIMENT_ENV_DIR "실험 환경 디렉토리명 (큐·런처 위치)" "${EXPERIMENT_ENV_DIR:-env}"
    ask EXPERIMENTS_CODE_DIR "실험 코드 디렉토리명" "${EXPERIMENTS_CODE_DIR:-code}"
    ask RESULTS_GLOB "결과 집계용 glob 패턴 (상대경로)" \
        "${RESULTS_GLOB:-results/*/metric/}"
else
    DOCKER_IMAGE="N/A"
    GPU_COUNT="0"
    DATASET_PATH="N/A"
    MOUNT_PATH="/data"
    RESULTS_PATH="${PROJECT_DIR}/results"
    EXPERIMENT_ENV_DIR="env"
    EXPERIMENTS_CODE_DIR="code"
    RESULTS_GLOB="results/*/metric/"
fi

# ── 섹션 3: Google Drive remote-share ────────────────────────────────────
header "=== 3. Google Drive Remote Share 설정 ==="
ask_yn USE_REMOTE_SHARE "Google Drive remote-share를 사용하시겠습니까?" "${USE_REMOTE_SHARE:-n}"

if [[ "$USE_REMOTE_SHARE" == "y" ]]; then
    ask RCLONE_REMOTE "rclone remote 이름 (rclone listremotes로 확인)" "${RCLONE_REMOTE:-gdrive}"
    ask GDRIVE_FOLDER "Google Drive 폴더명" "${GDRIVE_FOLDER:-${PROJECT_SLUG}-Remote}"
else
    RCLONE_REMOTE="gdrive"
    GDRIVE_FOLDER="${PROJECT_SLUG}-Remote"
fi

# ── 섹션 4: daily-research-runner ────────────────────────────────────────
header "=== 4. Daily Research Runner 설정 ==="
ask_yn USE_DAILY_RUNNER "매일 자동 리서치(daily-research-runner)를 활성화하시겠습니까?" "${USE_DAILY_RUNNER:-n}"

if [[ "$USE_DAILY_RUNNER" == "y" ]]; then
    ask DAILY_CRON_SCHEDULE "cron 일정 (기본: 매일 08:00)" "${DAILY_CRON_SCHEDULE:-0 8 * * *}"
else
    DAILY_CRON_SCHEDULE="0 8 * * *"
fi

# ── 섹션 5: Claude 바이너리 경로 ─────────────────────────────────────────
header "=== 5. Claude Code 바이너리 경로 ==="
CLAUDE_BIN_DETECTED=$(command -v claude 2>/dev/null || echo "$HOME/.local/bin/claude")
ask CLAUDE_BIN "Claude Code 바이너리 경로" "${CLAUDE_BIN:-$CLAUDE_BIN_DETECTED}"
CLAUDE_BIN_DIR=$(dirname "$CLAUDE_BIN")

# ── 섹션 6: ntfy 채널 ────────────────────────────────────────────────────
header "=== 6. ntfy 알림 채널 ==="
# setup-claude.sh가 생성한 채널 로드 시도
if [[ -f "$SCRIPT_DIR/.ntfy_channel" ]]; then
    NTFY_FROM_SETUP=$(grep 'NTFY_CHANNEL=' "$SCRIPT_DIR/.ntfy_channel" | cut -d= -f2 || true)
fi
ask NTFY_CHANNEL "ntfy 채널명 (setup-claude.sh에서 생성됨)" \
    "${NTFY_CHANNEL:-${NTFY_FROM_SETUP:-${PROJECT_SLUG}-$(openssl rand -hex 4)}}"

# ── 설정 파일 저장 ────────────────────────────────────────────────────────
header "=== 설정 저장 ==="
cat > "$CONF_FILE" << EOF
# .harness.conf — init-project.sh 생성 파일
# 재실행 시 이 값들이 기본값으로 사용됩니다.

DOMAIN="${DOMAIN}"
PROJECT_SLUG="${PROJECT_SLUG}"
PROJECT_DIR="${PROJECT_DIR}"
DOMAIN_KEYWORDS="${DOMAIN_KEYWORDS}"

USE_EXPERIMENT_RUNNER="${USE_EXPERIMENT_RUNNER}"
DOCKER_IMAGE="${DOCKER_IMAGE}"
GPU_COUNT="${GPU_COUNT}"
DATASET_PATH="${DATASET_PATH}"
MOUNT_PATH="${MOUNT_PATH}"
RESULTS_PATH="${RESULTS_PATH}"
EXPERIMENT_ENV_DIR="${EXPERIMENT_ENV_DIR}"
EXPERIMENTS_CODE_DIR="${EXPERIMENTS_CODE_DIR}"
RESULTS_GLOB="${RESULTS_GLOB}"

USE_REMOTE_SHARE="${USE_REMOTE_SHARE}"
RCLONE_REMOTE="${RCLONE_REMOTE}"
GDRIVE_FOLDER="${GDRIVE_FOLDER}"

USE_DAILY_RUNNER="${USE_DAILY_RUNNER}"
DAILY_CRON_SCHEDULE="${DAILY_CRON_SCHEDULE}"

CLAUDE_BIN="${CLAUDE_BIN}"
CLAUDE_BIN_DIR="${CLAUDE_BIN_DIR}"
NTFY_CHANNEL="${NTFY_CHANNEL}"
EOF
success ".harness.conf 저장 완료"

# ── 프로젝트 .claude 디렉토리 구조 생성 ──────────────────────────────────
header "=== .claude/ 디렉토리 구조 생성 ==="

CLAUDE_DIR="${PROJECT_DIR}/.claude"
mkdir -p "${CLAUDE_DIR}/agents"
mkdir -p "${CLAUDE_DIR}/skills/chief-orchestrator"
mkdir -p "${CLAUDE_DIR}/skills/dev-orchestrator"
mkdir -p "${CLAUDE_DIR}/skills/research-team"
mkdir -p "${CLAUDE_DIR}/skills/experiment-runner"
mkdir -p "${CLAUDE_DIR}/skills/notebooklm-research"
mkdir -p "${CLAUDE_DIR}/skills/daily-research-runner/logs"
mkdir -p "${CLAUDE_DIR}/skills/remote-share"
mkdir -p "${CLAUDE_DIR}/skills/nlm-reauth"
success ".claude/ 구조 생성 완료"

# ── 필수 프로젝트 디렉토리 생성 ─────────────────────────────────────────
header "=== 프로젝트 필수 디렉토리 생성 ==="
mkdir -p "${PROJECT_DIR}/research_outputs"
mkdir -p "${PROJECT_DIR}/dev_workspace"
mkdir -p "${PROJECT_DIR}/global_specs/handoffs"
mkdir -p "${PROJECT_DIR}/global_specs/logs"
mkdir -p "${PROJECT_DIR}/global_specs/system_prompts"
success "프로젝트 디렉토리 생성 완료"

# ── sed 치환 헬퍼 ─────────────────────────────────────────────────────────
# 특수문자를 이스케이프하여 sed에 안전하게 전달
escape_sed() {
    echo "$1" | sed 's/[\/&]/\\&/g; s/$/\\/'
    # 개행 없애기 위한 처리
    echo -n ""
}

apply_template() {
    local src="$1"
    local dst="$2"

    sed \
        -e "s|{{DOMAIN}}|${DOMAIN}|g" \
        -e "s|{{PROJECT_SLUG}}|${PROJECT_SLUG}|g" \
        -e "s|{{PROJECT_DIR}}|${PROJECT_DIR}|g" \
        -e "s|{{DOMAIN_KEYWORDS}}|${DOMAIN_KEYWORDS}|g" \
        -e "s|{{DOCKER_IMAGE}}|${DOCKER_IMAGE}|g" \
        -e "s|{{GPU_COUNT}}|${GPU_COUNT}|g" \
        -e "s|{{DATASET_PATH}}|${DATASET_PATH}|g" \
        -e "s|{{MOUNT_PATH}}|${MOUNT_PATH}|g" \
        -e "s|{{RESULTS_PATH}}|${RESULTS_PATH}|g" \
        -e "s|{{EXPERIMENT_ENV_DIR}}|${EXPERIMENT_ENV_DIR}|g" \
        -e "s|{{EXPERIMENTS_CODE_DIR}}|${EXPERIMENTS_CODE_DIR}|g" \
        -e "s|{{RESULTS_GLOB}}|${RESULTS_GLOB}|g" \
        -e "s|{{RCLONE_REMOTE}}|${RCLONE_REMOTE}|g" \
        -e "s|{{GDRIVE_FOLDER}}|${GDRIVE_FOLDER}|g" \
        -e "s|{{NTFY_CHANNEL}}|${NTFY_CHANNEL}|g" \
        -e "s|{{CLAUDE_BIN}}|${CLAUDE_BIN}|g" \
        -e "s|{{CLAUDE_BIN_DIR}}|${CLAUDE_BIN_DIR}|g" \
        "$src" > "$dst"
}

# ── templates 배포 ────────────────────────────────────────────────────────
header "=== 템플릿 파일 배포 ==="

# CLAUDE.md
apply_template \
    "${TEMPLATES_DIR}/CLAUDE.md.template" \
    "${PROJECT_DIR}/CLAUDE.md"
success "CLAUDE.md 생성"

# settings.local.json
cp "${TEMPLATES_DIR}/settings/settings.local.json" \
    "${CLAUDE_DIR}/settings.local.json"
success "settings.local.json 복사"

# agents — template 파일 치환
for tmpl in "${TEMPLATES_DIR}/agents/"*.template; do
    filename=$(basename "$tmpl" .template)
    apply_template "$tmpl" "${CLAUDE_DIR}/agents/${filename}"
    success "agents/${filename} 생성"
done

# agents — 범용 파일 복사 (.md, .template 없는 것)
for f in "${TEMPLATES_DIR}/agents/"*.md; do
    filename=$(basename "$f")
    cp "$f" "${CLAUDE_DIR}/agents/${filename}"
    success "agents/${filename} 복사"
done

# skills — 각 스킬 디렉토리 처리
for skill_dir in "${TEMPLATES_DIR}/skills/"*/; do
    skill_name=$(basename "$skill_dir")
    dst_dir="${CLAUDE_DIR}/skills/${skill_name}"
    mkdir -p "$dst_dir"

    for f in "${skill_dir}"*; do
        [[ -f "$f" ]] || continue
        fname=$(basename "$f")

        if [[ "$fname" == *.template ]]; then
            # 치환 후 확장자 제거
            dst_fname="${fname%.template}"
            apply_template "$f" "${dst_dir}/${dst_fname}"
            success "skills/${skill_name}/${dst_fname} 생성"
        else
            cp "$f" "${dst_dir}/${fname}"
            success "skills/${skill_name}/${fname} 복사"
        fi
    done
done

# run.sh에 실행 권한 부여
if [[ -f "${CLAUDE_DIR}/skills/daily-research-runner/run.sh" ]]; then
    chmod +x "${CLAUDE_DIR}/skills/daily-research-runner/run.sh"
    success "run.sh 실행 권한 설정"
fi

# ~/.claude/settings.json — ntfy 채널 적용
if [[ -f "${TEMPLATES_DIR}/settings/settings.json.template" ]]; then
    mkdir -p "$HOME/.claude"
    apply_template \
        "${TEMPLATES_DIR}/settings/settings.json.template" \
        "$HOME/.claude/settings.json"
    success "~/.claude/settings.json 갱신"
fi

# ── domain_guide.md 초기 파일 생성 ───────────────────────────────────────
DOMAIN_GUIDE="${PROJECT_DIR}/global_specs/system_prompts/domain_guide.md"
if [[ ! -f "$DOMAIN_GUIDE" ]]; then
    cat > "$DOMAIN_GUIDE" << EOF
# ${DOMAIN} 도메인 가이드

> 이 파일은 init-project.sh가 생성한 초기 템플릿입니다.
> Research Lead가 첫 세션에서 이 파일을 프로젝트에 맞게 채워주세요.

## 핵심 태스크 구분
- (예: 탐지 vs 공격, 분류 vs 생성 등 — 도메인에 맞게 수정)

## 평가 지표와 선택 기준
- (예: Accuracy, F1-score, AUC, EER 등)

## 데이터셋 가용성 이슈
- (사용 가능한 데이터셋 목록, 라이선스 이슈 등)

## 도메인 특수성 및 주의사항
- (도메인에서 흔히 발생하는 함정, 주의할 점)

## 계산 자원 추정 기준
- (GPU 요구사항, 학습 시간 어림 등)
EOF
    success "domain_guide.md 초기 파일 생성"
fi

# ── crontab 등록 (daily-research-runner) ─────────────────────────────────
if [[ "$USE_DAILY_RUNNER" == "y" ]]; then
    header "=== Crontab 등록 ==="
    CRON_CMD="${DAILY_CRON_SCHEDULE} ${CLAUDE_DIR}/skills/daily-research-runner/run.sh >> ${CLAUDE_DIR}/skills/daily-research-runner/logs/cron_system.log 2>&1"

    # 기존 crontab에 추가 (중복 방지)
    (crontab -l 2>/dev/null | grep -v 'daily-research-runner'; echo "$CRON_CMD") | crontab -
    success "Crontab 등록 완료"
    info "등록된 cron: $CRON_CMD"
    info "확인: crontab -l | grep daily-research"
fi

# ── 완료 안내 ─────────────────────────────────────────────────────────────
echo ""
echo "=================================================="
success "프로젝트 하네스 초기화 완료!"
echo "=================================================="
echo ""
info "생성된 구조:"
echo "  ${PROJECT_DIR}/"
echo "  ├── CLAUDE.md"
echo "  ├── .claude/"
echo "  │   ├── agents/          (8개 에이전트)"
echo "  │   ├── skills/          (8개 스킬)"
echo "  │   └── settings.local.json"
echo "  ├── research_outputs/"
echo "  ├── dev_workspace/"
echo "  └── global_specs/"
echo "      ├── handoffs/"
echo "      ├── logs/"
echo "      └── system_prompts/domain_guide.md"
echo ""
echo "=== 다음 단계 ==="
echo ""
echo "1. Claude Code를 실행합니다:"
echo "   cd ${PROJECT_DIR}"
echo "   claude"
echo ""
echo "2. Claude Code 내부에서 하네스 플러그인을 설치합니다:"
echo "   /install harness"
echo ""
echo "3. NotebookLM 인증 (미완료 시):"
echo "   nlm login"
echo ""
if [[ "$USE_REMOTE_SHARE" == "y" ]]; then
    echo "4. rclone Google Drive 설정 (미완료 시):"
    echo "   rclone config"
    echo "   → '${RCLONE_REMOTE}' remote를 Google Drive로 설정"
    echo ""
fi
echo "5. domain_guide.md를 도메인에 맞게 수정합니다:"
echo "   ${PROJECT_DIR}/global_specs/system_prompts/domain_guide.md"
echo ""
info "ntfy 알림 채널: https://ntfy.sh/${NTFY_CHANNEL}"
info "모바일 앱에서 위 채널을 구독하면 Claude 완료 알림을 받을 수 있습니다."
echo ""
