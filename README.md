# tmux-claude-switcher

tmux 전체에서 실행 중인 Claude Code 세션을 한 화면에서 모아보는 플러그인.
좌측에 세션 목록(상태 아이콘 포함), 우측에 선택된 세션의 라이브 프리뷰를 보여준다.

```
┌─ Claude Code 세션 ────┬─ api:0.0 claude:api-server ──────────────────┐
│ ● api:0.0 api-server  │                                              │
│ ✳ web:1.0 frontend    │   선택된 세션의 라이브 프리뷰 (1초 갱신)     │
│ ● infra:0.0 terraform │                                              │
│                       │                                              │
│ j/k 선택·Enter·q 닫기 │                                              │
└───────────────────────┴──────────────────────────────────────────────┘
```

## 요구사항

- tmux 3.x (3.5에서 테스트)
- macOS 기본 bash 3.2 호환 (별도 의존성 없음)

## 설치

### TPM

`~/.config/tmux/tmux.conf`에 추가:

```tmux
set -g @plugin 'joonhyungkimweb/tmux-claude-switcher'
```

`prefix + I`로 설치.

### 수동

```tmux
run-shell /path/to/tmux-claude-switcher/claude-switcher.tmux
```

## 사용법

| 키 | 동작 |
|---|---|
| `prefix + S` | 열기 / 닫기 (토글) |
| `j`/`k`, `↑`/`↓`, `C-n`/`C-p` | 세션 선택 (끝에서 순환) |
| `Enter` | 해당 세션으로 점프 |
| `q` | 닫기 |

열 때 최초 선택은 스위처를 연 위치 기준이다: 지금 있는 판이 Claude면 그 판, 아니면 같은 세션의 첫 Claude 판, 없으면 목록 첫 항목.

## 상태 아이콘

화면 하단 텍스트 기반 휴리스틱으로 Claude 상태를 추정한다.

| 아이콘 | 상태 |
|---|---|
| `●` (초록) | 입력 대기 (작업 완료, 유휴) |
| `❓` (빨강) | 확인 필요 (권한/질문 프롬프트) |
| `✳` (회색) | 작업 중 |
| `✖` | 세션 종료됨 |

## 설정

```tmux
set -g @claude-switcher-key "g"   # 바인딩 키 변경, 기본 S (run-shell 줄보다 위에)
```

## 구조

- `claude-switcher.tmux` — 진입점, 키 바인딩 등록
- `scripts/switcher.sh` — 각 판의 tty에서 claude 프로세스 탐색, 목록|프리뷰 윈도우 생성
- `scripts/list.sh` — 좌측 목록 UI. 선택된 판 id를 상태 파일에 기록하고 프리뷰를 wake
- `scripts/preview.sh` — 우측 프리뷰. 상태 파일이 가리키는 판을 `capture-pane`으로 미러링

프리뷰는 읽기 전용이며 원본 세션에 어떤 영향도 주지 않는다.
