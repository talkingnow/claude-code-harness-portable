# Claude Code 멀티에이전트 하네스 이식 패키지

이 패키지는 Claude Code 멀티에이전트 하네스를 **어느 연구/개발 도메인에서도** 사용할 수 있도록 이식 가능한 형태로 묶은 것입니다. 세 개의 스크립트(`install.sh` → `setup-claude.sh` → `init-project.sh`)를 순서대로 실행하면 멀티에이전트 파이프라인이 갖춰집니다.

---

## 개요

이 하네스는 **Research Team**(연구 합의)과 **Dev Team**(구현 검증)을 **Chief Orchestrator**가 순차 기동하는 3계층 하이브리드 멀티에이전트 시스템입니다.

| 역할 | 구성 | 하는 일 |
|------|------|---------|
| Chief Orchestrator | 스킬(1인) | 요구사항 번역, 팀 간 핸드오프 감독, 통합 보고 |
| Research Team | 4인 에이전트 팀 | SOTA 탐색, 실험 가능성 검증, 합의, 시각화 |
| Dev Team | 3인 에이전트 팀 | 코드 분석, 구현, 리뷰 |

주요 특징:
- 도메인 독립적 — 음성 딥페이크, 자연어 처리, CV 등 어느 분야든 적용 가능
- NotebookLM 기반 논문 분석 파이프라인 내장
- Docker 기반 실험 큐(Experiment Runner) 지원
- Google Drive 원격 공유(remote-share) 지원
- 매일 자동 리서치(daily-research-runner) cron 지원
- ntfy 모바일 알림 내장

---

## 시스템 요구사항

| 항목 | 최소 요구사항 |
|------|------------|
| OS | Ubuntu/Debian 20.04+ 또는 macOS |
| Node.js | v22 이상 |
| Python | 3.10 이상 (pip 포함) |
| 셸 | bash |
| 기타 | tmux, rclone (선택), Google Chrome (nlm 인증용) |

---

## 설치 순서

### 1단계. 시스템 도구 설치

```bash
chmod +x install.sh
bash install.sh
```

설치 항목:
- tmux (터미널 멀티플렉서)
- rclone (Google Drive 동기화, remote-share 사용 시 필요)
- Node.js 22+
- Google Chrome (NotebookLM headless 인증에 사용)
- rtk (선택적 — 토큰 효율 최적화 도구, 없어도 동작함)

### 2단계. Claude Code 설치

```bash
bash setup-claude.sh
```

수행 작업:
- npm global prefix 설정 (`~/.npm-global`)
- `@anthropic-ai/claude-code` 전역 설치
- `claude --dangerously-skip-permissions` alias(`claude-dangerous`) 설정
- `claude-recap` 설치 (대화 요약 도구)
- `notebooklm-mcp-cli`(`nlm`) 설치
- `nlm login` 실행 (브라우저 Google 계정 인증)
- ntfy 알림 채널 자동 생성 (형식: `<프로젝트슬러그>-<랜덤8자>`)
- `~/.claude/settings.json` 초기 생성

### 3단계. 프로젝트 초기화

```bash
bash init-project.sh
```

대화형 위저드가 다음 정보를 수집합니다:

1. **도메인** — 예: "음성 딥페이크 탐지", "자연어 처리", "의료 이미지 분석"
2. **프로젝트 슬러그** — 영문 소문자+언더스코어 (예: `audio_deepfake`)
3. **프로젝트 경로** — 절대 경로 (기본값: 현재 디렉토리)
4. **Experiment Runner** — Docker 이미지, GPU 수, 데이터셋 경로 등 (선택)
5. **Google Drive remote-share** — rclone remote 이름, 폴더명 (선택)
6. **daily-research-runner** — 자동 리서치 활성화 여부 + cron 일정 (선택)

수집된 값은 `.harness.conf`에 저장되며, templates 파일들이 `.claude/`에 배포됩니다.

### 4단계. 하네스 플러그인 설치 (Claude Code 내부)

프로젝트 디렉토리에서 Claude Code를 실행한 뒤:

```
cd /your/project
claude
```

Claude Code 내부에서:

```
/install harness
```

이 명령이 `harness-marketplace`의 스킬들을 `~/.claude/skills/`에 설치합니다.

> **참고**: `/install harness`는 Claude Code UI 내부에서만 실행 가능합니다. 터미널에서는 실행되지 않습니다.

### 5단계. NotebookLM 인증

setup-claude.sh에서 자동 실행되지만, 실패한 경우 수동으로:

```bash
nlm login
```

headless 서버 환경에서는 `.claude/skills/nlm-reauth/SKILL.md`를 참조하세요 (Xvfb + noVNC 방식).

### 6단계. (선택) Experiment Runner 설정

`init-project.sh`에서 Experiment Runner를 활성화한 경우:

1. Docker 이미지가 준비되어 있는지 확인
2. `env/launch/launch_8gpu.sh` (또는 단일 GPU용 `launch.sh`) 작성
3. `.claude/skills/experiment-runner/SKILL.md` 검토

### 7단계. (선택) Google Drive remote-share 설정

```bash
rclone config
```

안내에 따라 Google Drive를 `gdrive`(또는 설정한 이름) remote로 등록합니다.

---

## 디렉토리 구조 설명

init-project.sh 실행 후 프로젝트 디렉토리:

```
<PROJECT_DIR>/
├── CLAUDE.md                    ← 하네스 운영 규칙 (에이전트가 읽음)
├── .claude/
│   ├── agents/                  ← 에이전트 역할 정의 (8개)
│   │   ├── chief-orchestrator.md
│   │   ├── research-lead.md
│   │   ├── researcher.md
│   │   ├── research-assistant.md
│   │   ├── clerk.md
│   │   ├── analyzer.md
│   │   ├── developer.md
│   │   └── reviewer.md
│   ├── skills/                  ← 스킬 실행 매뉴얼 (8개)
│   │   ├── chief-orchestrator/SKILL.md
│   │   ├── dev-orchestrator/SKILL.md
│   │   ├── research-team/SKILL.md
│   │   ├── experiment-runner/SKILL.md
│   │   ├── notebooklm-research/SKILL.md
│   │   ├── daily-research-runner/
│   │   │   ├── SKILL.md
│   │   │   ├── run.sh           ← cron 진입점
│   │   │   └── research_queue.json
│   │   ├── remote-share/SKILL.md
│   │   └── nlm-reauth/SKILL.md
│   └── settings.local.json      ← AGENT_TEAMS 활성화 + 권한
├── research_outputs/            ← Research Team 산출물
├── dev_workspace/               ← Dev Team 작업 공간
└── global_specs/
    ├── handoffs/                ← Research → Dev 전달 명세 JSON
    ├── logs/                    ← 대시보드, 의사결정 로그
    └── system_prompts/
        └── domain_guide.md      ← 도메인별 가이드 (직접 작성)
```

---

## 에이전트/스킬 목록

| 에이전트/스킬 | 유형 | 역할 | 도메인 종속 |
|-------------|------|------|-----------|
| chief-orchestrator | 스킬+에이전트 | 총괄 오케스트레이터 | 일부 ({{DOMAIN}} 치환) |
| research-team | 스킬 | 4인 연구팀 실행 매뉴얼 | 일부 |
| research-lead | 에이전트 | 토론 조율, 핸드오프 작성 | 일부 |
| researcher | 에이전트 | SOTA·논문 탐색 | 일부 |
| research-assistant | 에이전트 | 실험 가능성 검증 | 일부 |
| clerk | 에이전트 | 시각화, 회의록 | 없음 |
| dev-orchestrator | 스킬 | Dev 팀 조율 | 없음 (범용) |
| analyzer | 에이전트 | 코드베이스 분석 | 없음 (범용) |
| developer | 에이전트 | 코드 구현 | 없음 (범용) |
| reviewer | 에이전트 | 코드 리뷰 | 없음 (범용) |
| experiment-runner | 스킬 | Docker 실험 큐 관리 | 일부 (경로 치환) |
| notebooklm-research | 스킬 | nlm 4-Phase 리서치 | 없음 (범용) |
| daily-research-runner | 스킬 | 자동 일일 리서치 cron | 일부 |
| remote-share | 스킬 | Google Drive 업로드 | 일부 (경로 치환) |
| nlm-reauth | 스킬 | NotebookLM 재인증 | 없음 (범용) |

---

## 첫 사용 예시

### 연구+구현 통합 요청 (chief-orchestrator)

Claude Code 실행 후:

```
음성 딥페이크를 탐지하는 baseline 모델을 만들어줘.
AASIST 논문을 참고하고, 한국어 데이터에 적용 가능한지 검토해줘.
```

chief-orchestrator가 자동으로:
1. Research Team → SOTA 탐색 + 실험 설계 합의
2. Dev Team → 코드 구현 + 리뷰

### 순수 연구 요청 (research-team)

```
최근 2년간 anti-spoofing 분야의 SOTA를 정리해줘.
```

### 순수 구현 요청 (dev-orchestrator)

```
models/detector.py에 배치 추론 기능을 추가해줘.
```

### 실험 제출 (experiment-runner)

```
code/07_Training_AASIST 실험을 GPU 0~3에 제출해줘.
```

---

## 트러블슈팅

### nlm login이 실패하는 경우 (headless 서버)

`.claude/skills/nlm-reauth/SKILL.md`를 참조하세요.
Xvfb + noVNC로 가상 디스플레이를 띄우고 브라우저에서 직접 로그인합니다.

### 에이전트 팀이 시작되지 않는 경우

`settings.local.json`에 `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1`이 설정되어 있는지 확인:

```bash
cat .claude/settings.local.json | grep AGENT_TEAMS
```

### 하네스 플러그인(/install harness)을 찾을 수 없는 경우

`~/.claude/settings.json`에 `extraKnownMarketplaces`가 올바르게 설정되어 있는지 확인:

```bash
cat ~/.claude/settings.json | grep -A5 extraKnownMarketplaces
```

### rclone이 Google Drive에 연결되지 않는 경우

```bash
rclone lsf gdrive:   # 또는 설정한 remote 이름
```

실패 시 `rclone config reconnect gdrive:` 으로 재인증.

### ntfy 알림이 오지 않는 경우

1. 채널 구독 확인: https://ntfy.sh/<채널명>
2. `~/.claude/settings.json`의 hooks에서 채널명 확인
3. 수동 테스트: `curl -d "test" https://ntfy.sh/<채널명>`

### experiment-runner에서 컨테이너를 찾을 수 없는 경우

```bash
sudo docker ps
# 컨테이너가 없으면:
bash .claude/skills/../env/launch/launch_8gpu.sh
```

---

## 스크립트 실행 권한

다운로드 후 최초 1회 실행 권한을 부여하세요:

```bash
chmod +x install.sh setup-claude.sh init-project.sh
```

---

## 라이선스 및 기여

이 패키지는 KorSDD 프로젝트의 하네스 구성을 일반화한 것입니다.
도메인별 수정 사항은 `global_specs/system_prompts/domain_guide.md`에 집중하세요.
에이전트/스킬 파일은 직접 편집하여 도메인에 맞게 조정할 수 있습니다.
