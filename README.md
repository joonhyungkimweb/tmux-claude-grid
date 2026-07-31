# tmux-claude-switcher

tmux 전체에서 실행 중인 Claude Code 세션을 fzf 팝업에서 골라 점프하는 플러그인.
좌측에 세션 목록(상태 아이콘 포함), 우측에 선택된 세션의 라이브 프리뷰를 보여준다.

```
╭──────────────────────────────────────────────────────────────────────╮
│ Claude Code ❯ api_    │ ┌─ 프리뷰 ─────────────────────────────────┐ │
│ ▌● api:0.0 api-server │ │                                          │ │
│  ✳ web:1.0 frontend   │ │   선택된 세션의 라이브 프리뷰            │ │
│  ● infra:0.0 infra    │ │                                          │ │
│                       │ │                                          │ │
│ enter 이동 · esc 닫기 │ │                                          │ │
╰──────────────────────────────────────────────────────────────────────╯
```

## 요구사항

- tmux 3.2+ (`display-popup`, 3.7에서 테스트)
- [fzf](https://github.com/junegunn/fzf) 0.56+
- macOS 기본 bash 3.2 호환

## 설치

### TPM

`~/.config/tmux/tmux.conf`에 추가:

```tmux
set -g @plugin 'joonhyungkimweb/tmux-claude-switcher'
```

`prefix + I`로 설치. fzf는 별도 설치 필요 (`brew install fzf`).

### 수동

```tmux
run-shell /path/to/tmux-claude-switcher/claude-switcher.tmux
```

## 사용법

| 키 | 동작 |
|---|---|
| `prefix + S` | 팝업 열기 |
| 타이핑 | 퍼지 검색으로 목록 필터 |
| `↑`/`↓`, `C-n`/`C-p`, `C-j`/`C-k` | 세션 선택 |
| `Enter` | 해당 세션으로 점프 |
| `Esc` / `C-c` | 닫기 |
| `C-r` | 목록·상태 아이콘 새로고침 |

열 때 최초 선택은 스위처를 연 위치 기준이다: 지금 있는 판이 Claude면 그 판, 아니면 같은 세션의 첫 Claude 판, 없으면 목록 첫 항목.

## 상태 아이콘

화면 하단 텍스트 기반 휴리스틱으로 Claude 상태를 추정한다. 목록의 아이콘은 팝업을 열 때 계산되며 `C-r`로 갱신할 수 있다 (프리뷰는 0.5초마다 자동 갱신, 간격 설정 가능).

| 아이콘 | 상태 |
|---|---|
| `●` (초록) | 입력 대기 (작업 완료, 유휴) |
| `❓` (빨강) | 확인 필요 (권한/질문 프롬프트) |
| `✳` (회색) | 작업 중 |
| `✖` | 세션 종료됨 |

## 설정

```tmux
set -g @claude-switcher-key "g"             # 바인딩 키 변경, 기본 S (run-shell 줄보다 위에)
set -g @claude-switcher-popup-width "90%"   # 팝업 너비 (기본 90%)
set -g @claude-switcher-popup-height "80%"  # 팝업 높이 (기본 80%)
set -g @claude-switcher-preview-interval "0.2"  # 프리뷰 갱신 간격 초 (기본 0.5)
```

## 구조

- `claude-switcher.tmux` — 진입점, 키 바인딩 등록
- `scripts/switcher.sh` — 단일 스크립트. 서브커맨드로 동작:
  - (기본) 런처: fzf/세션 존재 점검 후 `display-popup` 열기
  - `pick` — 팝업 내부에서 fzf 실행, 선택 시 해당 판으로 점프
  - `list` — 각 판의 tty에서 claude 프로세스를 찾아 목록 출력 (fzf reload용)
  - `preview` — 선택된 판을 `capture-pane`으로 주기적으로 미러링 (fzf preview용, 기본 0.5초)

프리뷰는 읽기 전용이며 원본 세션에 어떤 영향도 주지 않는다.
