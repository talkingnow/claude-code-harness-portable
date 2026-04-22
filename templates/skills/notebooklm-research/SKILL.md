---
name: notebooklm-research
description: "NotebookLM CLI(nlm)를 활용한 4-Phase 구조화 리서치 스킬. INIT→RESEARCH→GENERATE→EXPORT 순서로 논문/URL 소스를 수집·분석하여 Briefing Doc·Study Guide·Mind Map·Q&A를 research_outputs에 저장한다."
triggers:
  - "notebooklm으로 조사"
  - "nlm 리서치"
  - "노트북LM 분석"
  - "논문 NotebookLM에 올려"
---

# NotebookLM Research Skill

`nlm` CLI를 통해 Google NotebookLM의 4-Phase 리서치 파이프라인을 실행한다.
소스(PDF·URL·arXiv) 수집 → AI 분석 → 리포트 생성 → 로컬 저장의 전 과정을 자동화.

## 전제 조건

- `nlm` 설치됨: `which nlm` 확인
- 인증 상태: `nlm auth status` — 실패 시 `nlm login` 실행 후 재시작
- `task_slug`: 작업 식별자 (영문 소문자+언더스코어)
- `topic`: 리서치 주제 (자유 텍스트)
- 소스 목록: URL·arXiv ID·로컬 PDF 경로 중 1개 이상

## 입력 파라미터

```
task_slug   : korsdd_proposed_method   # 출력 디렉토리명에 사용
topic       : "GRL 기반 음성 딥페이크 탐지 domain adaptation"
sources     :
  - type: arxiv   id: 2509.23618        # arXiv ID (자동 PDF URL 변환)
  - type: url     url: https://...      # 웹 페이지 또는 PDF URL
  - type: file    path: /path/to/a.pdf  # 로컬 파일
  - type: web     query: "GRL anti-spoofing 2024"  # nlm research로 자동 탐색
notebook_alias : {task_slug}           # nlm alias로 등록할 이름 (기본: task_slug)
output_dir     : research_outputs/{task_slug}/nlm/  # 결과 저장 경로
generate       :
  - briefing    # Briefing Doc
  - study_guide # Study Guide
  - mindmap     # Mind Map
queries        :                        # GENERATE에서 수행할 질문 목록
  - "핵심 방법론과 KorSDD 적용 가능성을 요약해줘"
  - "각 논문의 EER 수치와 데이터셋을 비교해줘"
```

---

## Phase 1: INIT

### 1-1. 인증 확인

```bash
nlm auth status
```

출력에 `✓ Authenticated` 없으면:
```bash
nlm login
```
> 브라우저가 열리고 쿠키를 자동 추출. 완료 후 `✓ Successfully authenticated!` 확인.

### 1-2. 기존 노트북 확인 (중복 방지)

```bash
nlm alias get {notebook_alias} 2>/dev/null
```

- 존재하면: 기존 노트북 재사용. Phase 2로 진행.
- 없으면: 신규 생성.

### 1-3. 노트북 생성 및 alias 등록

```bash
# 노트북 생성
NOTEBOOK_ID=$(nlm notebook create "{topic} — {task_slug}" --json | jq -r '.id')

# alias 등록 (UUID 대신 사람이 읽기 쉬운 이름 사용)
nlm alias set {notebook_alias} $NOTEBOOK_ID

# 확인
nlm alias get {notebook_alias}
```

### 1-4. 출력 디렉토리 생성

```bash
mkdir -p research_outputs/{task_slug}/nlm/
```

### 1-5. 세션 정보 기록

```bash
cat > research_outputs/{task_slug}/nlm/session.json << EOF
{
  "task_slug": "{task_slug}",
  "topic": "{topic}",
  "notebook_alias": "{notebook_alias}",
  "notebook_id": "$NOTEBOOK_ID",
  "created_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "phase": "INIT_COMPLETE"
}
EOF
```

---

## Phase 2: RESEARCH

**2단계 구조:** 시드 소스 추가(2-A) → 능동적 딥 리서치 확장(2-B). 두 단계 모두 필수.

### Phase 2-A: 시드 소스 추가

제공된 논문·URL을 노트북에 추가한다.

#### 2A-1. arXiv 소스 추가

arXiv ID → PDF URL 자동 변환 후 추가:

```bash
# 예: id = 2509.23618
ARXIV_URL="https://arxiv.org/pdf/2509.23618"
nlm source add {notebook_alias} --url "$ARXIV_URL" --wait
```

`--wait` 플래그: 처리 완료까지 대기 (소스별로 반복).

#### 2A-2. URL 소스 추가

```bash
nlm source add {notebook_alias} --url "https://example.com/paper" --wait
```

#### 2A-3. 로컬 PDF 업로드

```bash
nlm source add {notebook_alias} --file /path/to/paper.pdf --wait
```

지원 형식: PDF, TXT, MD, DOCX, CSV, MP3, MP4, JPG, PNG 등

---

### Phase 2-B: 능동적 딥 리서치 확장 (필수)

> **시드 소스만으로는 충분하지 않다.** 시드 논문이 다루지 않는 인접 영역·최신 연구를
> nlm이 자율적으로 탐색하여 노트북을 확장한다. 이 단계는 선택이 아니라 **필수**다.

#### 2B-1. 핵심 쿼리로 딥 리서치 실행

주제와 관련된 핵심 쿼리를 2~3개 정해 deep 모드로 실행한다:

```bash
# 쿼리 1: 핵심 주제 탐색
nlm research start "{topic} SOTA 2024 2025" \
  --notebook-id {notebook_alias} --mode deep --auto-import

# 쿼리 2: 방법론 관점 탐색
nlm research start "{topic} domain adaptation anti-spoofing" \
  --notebook-id {notebook_alias} --mode deep --auto-import

# 쿼리 3: 데이터셋/평가 관점 (필요 시)
nlm research start "{topic} cross-lingual evaluation benchmark" \
  --notebook-id {notebook_alias} --mode deep --auto-import
```

> deep 모드: ~5분 소요, ~40-80 소스 탐색. fast 모드는 시간 제약 시에만 허용.

#### 2B-2. 딥 리서치 후 소스 목록 갱신

```bash
# 전체 소스 목록 저장 (시드 + 딥 리서치 발굴 소스 모두 포함)
nlm source list {notebook_alias} --full > research_outputs/{task_slug}/nlm/sources.txt
nlm source list {notebook_alias} --url  > research_outputs/{task_slug}/nlm/paper_list.txt
```

---

## Phase 3: GENERATE

소스 처리 완료 후 리포트·다이어그램을 생성하고, Briefing Doc을 독해하며 반복 Q&A로 심층 분석한다.

### 3-1. 노트북 전체 요약 (사전 확인)

```bash
nlm notebook describe {notebook_alias}
```

### 3-2. Briefing Doc 생성

```bash
nlm report create {notebook_alias} --format "Briefing Doc" --confirm
```

> 생성 후 artifact ID 기록: `ARTIFACT_BRIEFING=<출력된 ID>`

### 3-3. Study Guide 생성

```bash
nlm report create {notebook_alias} --format "Study Guide" --confirm
```

> `ARTIFACT_STUDY=<출력된 ID>`

### 3-4. Mind Map 생성

```bash
nlm mindmap create {notebook_alias} --title "{topic} Mind Map" --confirm
```

> `ARTIFACT_MINDMAP=<출력된 ID>`

### 3-5. Artifact 생성 완료 대기

```bash
nlm studio status {notebook_alias}
```

모든 artifact 상태가 `COMPLETE`일 때까지 30초 간격으로 재확인.

### 3-6. Briefing Doc 독해 및 반복 Q&A 루프

> **이 단계는 단순 질문 나열이 아니다.** Briefing Doc을 먼저 읽고, 이해가 불충분한
> 부분·추가 조사가 필요한 부분을 능동적으로 파악한 뒤 nlm에게 설명과 탐색을 요청한다.
> 모든 질의·응답은 `nlm_query_log.md`에 누적 기록한다.

#### 3-6-1. 쿼리 로그 초기화

```bash
cat > research_outputs/{task_slug}/nlm/nlm_query_log.md << EOF
# NLM Query Log — {topic}
**노트북:** {notebook_alias}  
**시작:** $(date -u +%Y-%m-%dT%H:%M:%SZ)

---
EOF
```

#### 3-6-2. 사전 정의 queries 실행

`queries` 파라미터의 각 질문을 순서대로 실행하고 로그에 기록:

```bash
QUERY_N=1
for QUERY in "${QUERIES[@]}"; do
  QFILE="research_outputs/{task_slug}/nlm/query_$(printf '%02d' $QUERY_N).txt"
  nlm notebook query {notebook_alias} "$QUERY" > "$QFILE"

  # 쿼리 로그 누적
  cat >> research_outputs/{task_slug}/nlm/nlm_query_log.md << EOF

## Q$QUERY_N: $QUERY
$(cat "$QFILE")

---
EOF
  QUERY_N=$((QUERY_N + 1))
done
```

#### 3-6-3. 반복 명료화 루프 (Researcher 주도)

Briefing Doc(`nlm/briefing_doc.md`)을 읽은 후, 아래 기준으로 추가 질의를 결정한다:

**추가 질의 트리거:**
- 논문 내 수식·알고리즘이 불명확한 경우 → 설명 요청
- 두 논문 간 방법론 비교가 필요한 경우 → 비교 질의
- 새로운 관련 키워드가 발견된 경우 → 추가 탐색 질의

```bash
# 명료화 질의 예시 (Researcher가 필요시 추가 실행)
nlm notebook query {notebook_alias} \
  "IB-CAAN의 confidence-weighted GRL과 일반 GRL의 gradient 크기 차이를 수식으로 설명해줘" \
  >> research_outputs/{task_slug}/nlm/nlm_query_log.md

# 추가 조사가 필요한 경우: 새 쿼리로 딥 리서치 재실행
nlm research start "새로 발견된 키워드 관련 탐색" \
  --notebook-id {notebook_alias} --mode deep --auto-import
```

**루프 종료 조건:** 다음 중 하나 충족 시 루프 종료.
- Briefing Doc의 모든 핵심 주장에 대해 nlm이 원문 근거를 제시함
- 추가 질의 3회 이상 실행하여 새로운 정보가 더 이상 나오지 않음
- 총 질의 횟수 10회 초과 (강제 종료)

---

## Phase 4: EXPORT

생성된 artifact를 로컬 파일로 저장하고 md 리포트를 작성한다.

### 4-1. Artifact 다운로드

```bash
# Briefing Doc 다운로드
nlm download report {notebook_alias} $ARTIFACT_BRIEFING \
  --output research_outputs/{task_slug}/nlm/briefing_doc.md

# Study Guide 다운로드
nlm download report {notebook_alias} $ARTIFACT_STUDY \
  --output research_outputs/{task_slug}/nlm/study_guide.md

# Mind Map 다운로드
nlm download report {notebook_alias} $ARTIFACT_MINDMAP \
  --output research_outputs/{task_slug}/nlm/mindmap.md
```

### 4-2. 소스 paper_list.txt 생성

NotebookLM에 추가된 소스 URL 목록을 저장 (다음 실행 시 재사용 가능):

```bash
nlm source list {notebook_alias} --url \
  > research_outputs/{task_slug}/nlm/paper_list.txt
```

### 4-3. 최종 통합 리포트 작성 (md)

다음 파일들을 종합하여 `{NN}_nlm_synthesis.md` 작성:

```markdown
# NotebookLM 리서치 결과 — {topic}
**생성일:** {date}
**노트북:** {notebook_alias} ({notebook_id})
**소스 수:** {source_count}

## Briefing Doc 요약
{briefing_doc 첫 500자 또는 핵심 섹션}

## Study Guide 핵심
{study_guide 핵심 Q&A}

## Q&A 질의 결과
{query_01.txt 내용}
{query_02.txt 내용}

## 소스 목록
{paper_list.txt 내용}
```

> 파일명은 `research_outputs/{task_slug}/` 내 기존 md 파일 번호 다음 번호로 넘버링.
> 예: 기존 최대 번호가 09이면 `10_nlm_synthesis.md`

### 4-4. 세션 정보 업데이트

```bash
# session.json phase 갱신
jq '.phase = "EXPORT_COMPLETE" | .exported_at = now | todate' \
  research_outputs/{task_slug}/nlm/session.json > /tmp/session_tmp.json \
  && mv /tmp/session_tmp.json research_outputs/{task_slug}/nlm/session.json
```

---

## 산출물 구조

```
research_outputs/{task_slug}/
  nlm/
    session.json          # 노트북 ID, alias, 타임스탬프
    sources.txt           # 추가된 소스 전체 목록 (full, 딥 리서치 발굴 포함)
    paper_list.txt        # 소스 URL 목록 (재사용용)
    briefing_doc.md       # Briefing Doc 원문
    study_guide.md        # Study Guide 원문
    mindmap.md            # Mind Map 원문
    query_01.txt          # 사전 정의 Q&A 결과 1
    query_02.txt          # 사전 정의 Q&A 결과 2
    ...
    nlm_query_log.md      # 전체 질의·응답 누적 로그 (반복 명료화 포함)
  {NN}_nlm_synthesis.md   # 통합 리포트 (넘버링 적용)
```

---

## 에러 핸들링

| 상황 | 대응 |
|------|------|
| `auth status` 실패 | `nlm login` 실행 → 브라우저 열림 → 재인증 후 재시작 |
| `source add` 타임아웃 | `--wait` 없이 추가 후 `nlm studio status`로 별도 모니터링 |
| arXiv PDF 접근 불가 | `https://arxiv.org/abs/{id}` 페이지 URL로 대체 |
| artifact 생성 실패 | `nlm studio status`로 오류 확인, 재시도 1회 |
| 로컬 파일 없음 | `download_papers.py` 또는 `wget` 으로 사전 다운로드 |
| alias 중복 | 기존 노트북 재사용 (Phase 1-2 참조) |

---

## arXiv 자동 다운로드 헬퍼

sota_review.md에서 arXiv URL을 추출하여 일괄 다운로드:

```python
# download_papers.py
import subprocess, re
from pathlib import Path

def download_arxiv_papers(sota_review_path: str, output_dir: str = "research_outputs/papers"):
    text = Path(sota_review_path).read_text()
    # arXiv ID 패턴 추출 (NNNN.NNNNN 형식)
    ids = re.findall(r'arxiv[.\s:/]+(\d{4}\.\d{4,5})', text, re.IGNORECASE)
    urls = re.findall(r'https://arxiv\.org/(?:pdf|abs)/[\d.]+', text)

    out = Path(output_dir)
    out.mkdir(parents=True, exist_ok=True)

    all_urls = list(set(urls))
    for aid in set(ids):
        all_urls.append(f"https://arxiv.org/pdf/{aid}")

    for url in all_urls:
        arxiv_id = url.rstrip('/').split('/')[-1]
        dest = out / f"{arxiv_id}.pdf"
        if dest.exists():
            print(f"Skip (exists): {arxiv_id}.pdf")
            continue
        result = subprocess.run(
            ["wget", "-q", "--user-agent", "Mozilla/5.0", "-O", str(dest), url],
            capture_output=True
        )
        status = "OK" if result.returncode == 0 else "FAIL"
        print(f"[{status}] {arxiv_id}.pdf")

    return str(out)

if __name__ == "__main__":
    import sys
    sota_path = sys.argv[1] if len(sys.argv) > 1 else "research_outputs/korsdd_proposed_method/03_sota_review.md"
    out = download_arxiv_papers(sota_path)
    print(f"\nDownloaded to: {out}")
    print("Next: nlm source add <notebook> --file <pdf> --wait")
```

실행:
```bash
python download_papers.py research_outputs/{task_slug}/03_sota_review.md
```

---

## 빠른 실행 예시 (KorSDD 사용 사례)

```bash
# 1. 인증 확인
nlm auth status

# 2. 노트북 생성 및 alias 등록
NBID=$(nlm notebook create "KorSDD Proposed Method Research" --json | jq -r '.id')
nlm alias set korsdd_proposed $NBID

# 3. arXiv 논문 추가 (sota_review.md 기반)
nlm source add korsdd_proposed --url "https://arxiv.org/pdf/2509.23618" --wait  # IB-CAAN
nlm source add korsdd_proposed --url "https://arxiv.org/pdf/2602.01032" --wait  # HierCon
nlm source add korsdd_proposed --url "https://arxiv.org/pdf/2603.02364" --wait  # LRLspoof
nlm source add korsdd_proposed --url "https://arxiv.org/pdf/2501.14240" --wait  # LSR
nlm source add korsdd_proposed --url "https://arxiv.org/pdf/2603.07935" --wait  # CORAL

# 4. 리포트 생성
nlm report create korsdd_proposed --format "Briefing Doc" --confirm
nlm report create korsdd_proposed --format "Study Guide" --confirm
nlm mindmap create korsdd_proposed --confirm

# 5. Q&A
nlm notebook query korsdd_proposed \
  "GRL과 이중임베딩 조합의 근거가 되는 논문과 방법론을 요약해줘"

# 6. 소스 목록 저장
nlm source list korsdd_proposed --url > research_outputs/korsdd_proposed_method/nlm/paper_list.txt
```
