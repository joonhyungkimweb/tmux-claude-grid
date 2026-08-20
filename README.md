# tmux-agent-switcher

tmux 전체에서 실행 중인 CLI 에이전트(Claude Code, Codex 등) 세션을 fzf 팝업에서 골라 점프하는 플러그인.
좌측 목록은 에이전트 → 세션명 순으로 정렬되며, 항목 맨 앞에 에이전트명이 고유 색(claude 오렌지, codex 파랑)으로 표시된다. 우측은 선택된 세션의 라이브 프리뷰.

```
╭─────────────────────────────────────────────────────────────────────────╮
│ Agent ❯ api_             │ ┌─ 프리뷰 ─────────────────────────────────┐ │
│ ▌claude api:0.0 sh (api) │ │                                          │ │
│  claude web:0.0 sh (web) │ │   선택된 세션의 라이브 프리뷰            │ │
│  codex  api:1.0 sh (api) │ │                                          │ │
│                          │ │                                          │ │
│ enter 이동 · esc 닫기    │ │                                          │ │
╰─────────────────────────────────────────────────────────────────────────╯
```

## 요구사항

- tmux 3.2+ (`display-popup`, 3.7에서 테스트)
- [fzf](https://github.com/junegunn/fzf) 0.56+
- macOS 기본 bash 3.2 호환

## 설치

### TPM

`~/.config/tmux/tmux.conf`에 추가:

```tmux
set -g @plugin 'joonhyungkimweb/tmux-agent-switcher'
```

`prefix + I`로 설치. fzf는 별도 설치 필요 (`brew install fzf`).

### 수동

```tmux
run-shell /path/to/tmux-agent-switcher/agent-switcher.tmux
```

## 사용법

tmux 명령 프롬프트(`prefix + :`)에서 실행:

```tmux
agent-switcher
```

원한다면 `@agent-switcher-key`를 설정해 단축키로도 실행할 수 있다.

| 키 | 동작 |
|---|---|
| `prefix + 설정한 키` | 팝업 열기 |
| 타이핑 | 퍼지 검색으로 목록 필터 |
| `↑`/`↓`, `C-n`/`C-p`, `C-j`/`C-k` | 세션 선택 |
| `Enter` | 해당 세션으로 점프 |
| `Esc` / `C-c` | 닫기 |
| `C-r` | 목록 새로고침 |

열 때 최초 선택은 스위처를 연 위치 기준이다: 지금 있는 판이 에이전트면 그 판, 아니면 같은 세션의 첫 에이전트 판, 없으면 목록 첫 항목.

## 설정

```tmux
set -g @agent-switcher-key "g"             # 바인딩 키 (미설정 시 바인딩하지 않음)
set -g @agent-switcher-popup-width "90%"   # 팝업 너비 (기본 90%)
set -g @agent-switcher-popup-height "80%"  # 팝업 높이 (기본 80%)
set -g @agent-switcher-preview-interval "0.2"  # 프리뷰 갱신 간격 초 (기본 0.5)
set -g @agent-switcher-procs "claude|codex|aider"  # 탐지할 프로세스 (기본 claude|codex)
```

`@agent-switcher-key`는 수동 설치 시 `run-shell` 줄보다 위에 설정해야 한다.

## 구조

- `agent-switcher.tmux` — 진입점, `agent-switcher` 명령 및 선택적 키 바인딩 등록
- `scripts/switcher.sh` — 단일 스크립트. 서브커맨드로 동작:
  - (기본) 런처: fzf/세션 존재 점검 후 `display-popup` 열기
  - `pick` — 팝업 내부에서 fzf 실행, 선택 시 해당 판으로 점프
  - `list` — 각 판의 tty에서 에이전트 프로세스를 찾아 목록 출력 (fzf reload용)
  - `preview` — 선택된 판을 `capture-pane`으로 주기적으로 미러링 (fzf preview용, 기본 0.5초)

프리뷰는 읽기 전용이며 원본 세션에 어떤 영향도 주지 않는다.
