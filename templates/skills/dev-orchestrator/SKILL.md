---
name: dev-orchestrator
description: "소프트웨어 개발 에이전트 팀을 조율하는 오케스트레이터. 기능 추가, 버그 수정, 코드 수정, 리팩토링, 코드 리뷰 요청 시 반드시 이 스킬을 사용할 것. 후속 작업: 이전 구현 수정, 재구현, 부분 수정, 업데이트, 보완, 다시 작업, 이전 결과 개선 요청 시에도 반드시 이 스킬을 사용."
---

# Dev Orchestrator

Analyzer → Developer → Reviewer 에이전트 팀을 조율하여 소프트웨어 개발 작업을 완수하는 통합 스킬.

## 실행 모드: 에이전트 팀

## 에이전트 구성

| 팀원 | 에이전트 타입 | 역할 | 출력 |
|------|-------------|------|------|
| analyzer | Explore | 코드베이스 탐색 및 요구사항 분석 | `dev_workspace/01_analyzer_analysis.md` |
| developer | general-purpose | 코드 구현/수정 | 코드 변경 + `dev_workspace/02_developer_summary.md` |
| reviewer | general-purpose | 코드 리뷰 및 품질 검증 | `dev_workspace/03_reviewer_report.md` |

## 워크플로우

### Phase 0: 컨텍스트 확인

기존 산출물 존재 여부를 확인한다:

1. `dev_workspace/` 디렉토리 존재 여부 확인
2. 실행 모드 결정:
   - **`dev_workspace/` 미존재** → 초기 실행. Phase 1로 진행
   - **`dev_workspace/` 존재 + 부분 수정 요청** → 부분 재실행. 해당 에이전트만 재호출하고 기존 산출물 중 수정 대상만 덮어씀
   - **`dev_workspace/` 존재 + 새 작업 요청** → 새 실행. 기존 `dev_workspace/`를 `_workspace_{YYYYMMDD_HHMMSS}/`로 이동 후 Phase 1 진행
3. 부분 재실행 시: 이전 산출물 경로를 프롬프트에 포함하여 에이전트가 기존 결과를 읽고 피드백 반영

### Phase 1: 준비

1. 사용자 입력 분석 — 작업 유형(기능 추가/버그 수정/리팩토링) 및 범위 파악
2. **프로젝트 컨텍스트 감지** — 대상 프로젝트의 구조를 파악하여 에이전트 프롬프트에 주입할 컨텍스트를 결정한다:
   - 모노레포 여부 (workspaces 설정 확인)
   - 프론트엔드 프레임워크 (Next.js, React Native, Expo 등)
   - 타입 시스템 (TypeScript/JavaScript)
   - 공유 패키지 존재 여부와 구조
3. `dev_workspace/` 및 `dev_workspace/00_input/` 디렉토리 생성
4. 작업 요청서 저장:

```
dev_workspace/00_input/task.md
---
# 작업 요청서

## 작업 유형
{기능 추가 / 버그 수정 / 리팩토링 / 기타}

## 요청 내용
{사용자 원문 그대로}

## 대상 프로젝트
{작업 디렉토리 경로}

## 프로젝트 컨텍스트
- 구조: {모노레포/단일 앱}
- 기술 스택: {Next.js, React Native, TypeScript 등}
- 공유 패키지: {있으면 경로와 역할}
- 주의사항: {크로스 플랫폼 영향, 탐색 제외 경로 등}

## 우선순위
{BLOCKER / HIGH / MEDIUM / LOW}
```

### Phase 2: 팀 구성

팀 생성:

```
TeamCreate(
  team_name: "dev-team",
  members: [
    {
      name: "analyzer",
      agent_type: "Explore",
      model: "opus",
      prompt: "당신은 analyzer 에이전트입니다. .claude/agents/analyzer.md의 역할 정의를 따르세요.
               작업: dev_workspace/00_input/task.md를 읽고 코드베이스를 탐색하여 분석 문서를 작성하세요.
               주의: node_modules/, .next/, .expo/, __pycache__/, 빌드 산출물은 탐색하지 마세요.
               출력: dev_workspace/01_analyzer_analysis.md
               완료 후: SendMessage({to: 'leader'}, '분석 완료: dev_workspace/01_analyzer_analysis.md')"
    },
    {
      name: "developer",
      agent_type: "general-purpose",
      model: "opus",
      prompt: "당신은 developer 에이전트입니다. .claude/agents/developer.md의 역할 정의를 따르세요.
               Analyzer가 분석을 완료하면 dev_workspace/01_analyzer_analysis.md를 읽고 구현을 시작하세요.
               완료 후: dev_workspace/02_developer_summary.md 작성, SendMessage({to: 'leader'}, '구현 완료')"
    },
    {
      name: "reviewer",
      agent_type: "general-purpose",
      model: "opus",
      prompt: "당신은 reviewer 에이전트입니다. .claude/agents/reviewer.md의 역할 정의를 따르세요.
               Developer가 구현을 완료하면 코드와 dev_workspace/02_developer_summary.md를 읽고 리뷰를 시작하세요.
               완료 후: dev_workspace/03_reviewer_report.md 작성, SendMessage({to: 'leader'}, '리뷰 완료: APPROVED/CHANGES_REQUESTED')"
    }
  ]
)
```

작업 등록:

```
TaskCreate(tasks: [
  {
    title: "코드베이스 분석",
    description: "dev_workspace/00_input/task.md 기반 코드베이스 탐색 및 분석 문서 작성",
    assignee: "analyzer"
  },
  {
    title: "기능 구현",
    description: "Analyzer 분석 기반 코드 구현/수정 및 구현 요약 작성",
    assignee: "developer",
    depends_on: ["코드베이스 분석"]
  },
  {
    title: "코드 리뷰",
    description: "구현된 코드의 품질 검증 및 리뷰 보고서 작성",
    assignee: "reviewer",
    depends_on: ["기능 구현"]
  }
])
```

### Phase 3: 분석 + 구현 + 리뷰 (파이프라인)

**실행 방식:** 팀원들이 자체 조율 (파이프라인 순서)

**통신 규칙:**
- Analyzer 완료 → Developer에게 분석 파일 경로 공유 (SendMessage 또는 공유 작업 목록)
- Developer 완료 → Reviewer에게 구현 요약 파일 경로 공유
- Reviewer가 CHANGES_REQUESTED → Developer에게 구체적 수정 요청 (최대 2회 반복)
- Reviewer가 APPROVED → 리더에게 최종 승인 알림

**리더 모니터링:**
- 팀원이 유휴 상태가 되면 자동 알림 수신
- 막힌 팀원에게 SendMessage로 가이드 또는 작업 재할당
- TaskGet으로 전체 진행률 확인

**산출물 경로:**

| 팀원 | 출력 |
|------|------|
| analyzer | `dev_workspace/01_analyzer_analysis.md` |
| developer | 프로젝트 파일 직접 수정 + `dev_workspace/02_developer_summary.md` |
| reviewer | `dev_workspace/03_reviewer_report.md` |

### Phase 4: 결과 수집 및 보고

1. 모든 작업 완료 확인 (TaskGet)
2. `dev_workspace/03_reviewer_report.md` 읽기
3. 최종 결과 요약을 사용자에게 보고:
   - 구현된 변경 사항 목록
   - 리뷰 판정 (APPROVED / 보류 사항)
   - 생성/수정된 파일 목록
   - 프론트엔드 품질 체크 결과 (해당 시)

### Phase 5: 정리

1. 팀원들에게 종료 요청 (SendMessage)
2. TeamDelete
3. `dev_workspace/` 보존 (감사 추적용)
4. 사용자에게 결과 요약 보고 및 피드백 요청

## 데이터 흐름

```
[리더] → TeamCreate → [analyzer] → 01_analysis.md
                                         ↓
                    [developer] reads → 구현 완료 → 02_summary.md
                                                         ↓
                    [reviewer] reads → 리뷰 → 03_report.md
                                                  ↓
                    [리더] reads → 사용자 보고
```

## 에러 핸들링

| 상황 | 전략 |
|------|------|
| analyzer 실패 | 리더가 직접 Glob/Grep으로 기본 분석 수행 후 developer 진행 |
| developer 실패 | SendMessage로 상태 확인 → 1회 재시작. 재실패 시 사용자에게 보고 |
| reviewer CHANGES_REQUESTED 2회 초과 | 현재 상태를 사용자에게 보고하고 수동 개입 요청 |
| 팀원 과반 실패 | 팀 해체 후 사용자에게 알리고 진행 여부 확인 |
| 타임아웃 | 완료된 단계까지의 결과를 정리하여 부분 산출물로 보고 |

## 테스트 시나리오

### 정상 흐름
1. 사용자: "공유 패키지에 formatDate 유틸리티 함수를 추가하고, 웹앱의 중복 정의를 제거해줘"
2. Phase 1: task.md 생성 (프로젝트 컨텍스트: 모노레포, shared/web/native)
3. Phase 2: dev-team 구성 (analyzer + developer + reviewer)
4. analyzer: shared/src 탐색, web 내 formatDate 중복 위치 파악 → 01_analysis.md
5. developer: shared에 함수 추가, web에서 import 경로 변경, 중복 제거 → 02_summary.md
6. reviewer: shared export 확인, web import 정상 여부, native 호환성 검증 → 03_report.md (APPROVED)
7. Phase 4: 변경 파일 목록 + APPROVED 보고

### 에러 흐름
1. reviewer가 native에서 새 shared export를 사용하는 곳을 발견하나 import 미갱신 → CHANGES_REQUESTED
2. developer에게 SendMessage로 native 쪽 import 수정 요청
3. developer 수정 완료 → reviewer 재검토
4. reviewer APPROVED → 리더에게 최종 승인 알림
