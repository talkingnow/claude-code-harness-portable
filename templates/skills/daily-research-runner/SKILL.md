---
name: daily-research-runner
description: "매일 오전 08:00에 research_queue.json의 pending 항목을 자동으로 헤비 리서치(research-team 스킬)로 실행하고 logs/에 보고서를 저장한다."
triggers:
  - "데일리 리서치"
  - "daily research"
  - "리서치 큐"
  - "자동 리서치"
---

# Daily Research Runner

매일 오전 08:00 시스템 crontab이 `run.sh`를 호출하여 `research_queue.json`의 첫 번째
`pending` 항목을 헤비 리서치로 실행하고 `logs/`에 결과를 저장한다.

## 파일 구조

```
~/.claude/skills/daily-research-runner/
├── SKILL.md                        # 이 파일
├── research_queue.json             # 리서치 작업 큐
├── run.sh                          # crontab 진입점
└── logs/
    ├── YYYY-MM-DD_run.log          # 실행 로그
    ├── YYYY-MM-DD_{id}_report.md   # Claude 전체 출력
    └── YYYY-MM-DD_summary.md       # 1페이지 요약 보고서
```

---

## 최초 설치: crontab 등록

```bash
# 편집기 열기
crontab -e

# 다음 줄 추가 (매일 08:00)
0 8 * * * /home/shin/.claude/skills/daily-research-runner/run.sh >> /home/shin/.claude/skills/daily-research-runner/logs/cron_system.log 2>&1
```

등록 확인:
```bash
crontab -l | grep daily-research
```

---

## 리서치 큐 관리

### 작업 추가

`research_queue.json`의 `tasks` 배열에 항목 추가:

```json
{
  "id": "고유_식별자",
  "project_dir": "/home/shin/exps/code/KorSDD",
  "task_slug": "디렉토리명_영문소문자",
  "topic": "리서치 주제 (자유 텍스트)",
  "skill": "research-team",
  "status": "pending",
  "scheduled_for": null,
  "started_at": null,
  "completed_at": null,
  "report_path": null
}
```

`status` 값:
- `pending`   — 실행 대기 (큐 상단부터 순서대로 실행)
- `running`   — 현재 실행 중
- `completed` — 완료 (history로 이동)
- `failed`    — 실패 (history로 이동, 수동 재등록 필요)

### 순서 변경

`tasks` 배열에서 항목 순서를 바꾸면 실행 순서가 바뀐다.

### 작업 확인

```bash
# 대기 중인 작업 목록
python3 -c "
import json
q = json.load(open('/home/shin/.claude/skills/daily-research-runner/research_queue.json'))
for t in q['tasks']:
    print(f\"[{t['status']}] {t['id']}: {t['topic'][:60]}\")
"

# 완료 이력
python3 -c "
import json
q = json.load(open('/home/shin/.claude/skills/daily-research-runner/research_queue.json'))
for t in q['history']:
    print(f\"{t['completed_at'][:10]} [{t['status']}] {t['id']}\")
"
```

---

## 보고서 확인

```bash
# 오늘 요약 보고서
cat ~/.claude/skills/daily-research-runner/logs/$(date +%Y-%m-%d)_summary.md

# 최근 실행 로그
tail -50 ~/.claude/skills/daily-research-runner/logs/$(date +%Y-%m-%d)_run.log

# 전체 Claude 출력 (상세)
ls ~/.claude/skills/daily-research-runner/logs/
```

---

## 수동 실행 (테스트)

```bash
# 즉시 실행 (큐의 첫 pending 항목)
~/.claude/skills/daily-research-runner/run.sh

# 실행 중 로그 확인
tail -f ~/.claude/skills/daily-research-runner/logs/$(date +%Y-%m-%d)_run.log
```

---

## 에러 핸들링

| 상황 | 대응 |
|------|------|
| 큐가 비어있음 | 로그에 기록 후 정상 종료 |
| claude 명령 실패 | status=failed로 history 이동, 로그 저장 |
| 프로젝트 디렉토리 없음 | run.sh의 `cd` 실패 → cron_system.log에 오류 기록 |
| 이미 running 상태 항목 | 다음 pending 항목으로 건너뜀 (충돌 방지) |

---

## Claude Code 내에서 호출 시 (수동)

이 스킬을 트리거하면 현재 큐 상태를 보고하고 다음 실행 예정 작업을 안내한다.

```
사용자: "데일리 리서치 큐 현황 보여줘"
사용자: "리서치 큐에 {주제} 추가해줘"
사용자: "데일리 리서치 지금 실행해줘"
```
